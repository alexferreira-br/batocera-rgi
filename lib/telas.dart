import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'main.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

// ---------------------------------------------------------------
// Utilitários
// ---------------------------------------------------------------

Future<dynamic> apiGet(BatoceraHost host, String caminho) async {
  final r = await http
      .get(Uri.parse('${host.baseUrl}$caminho'))
      .timeout(const Duration(seconds: 20));
  return jsonDecode(utf8.decode(r.bodyBytes, allowMalformed: true));
}

String _ano(dynamic v) {
  final t = v?.toString() ?? '';
  return t.length >= 4 ? t.substring(0, 4) : '';
}

String _tempo(dynamic v) {
  final seg = int.tryParse(v?.toString() ?? '') ?? 0;
  if (seg <= 0) return '';
  final h = seg ~/ 3600;
  final m = (seg % 3600) ~/ 60;
  return h > 0 ? '${h}h ${m}min' : '${m}min';
}

String _nota(dynamic v) {
  final d = double.tryParse(v?.toString() ?? '');
  if (d == null || d <= 0) return '';
  return '${(d * 100).round()}%';
}

final Map<String, Future<bool>> _cacheManual = {};

/// Confere se o arquivo do manual existe de fato no Batocera.
Future<bool> manualExiste(BatoceraHost host, Map<String, dynamic> jogo) {
  final m = jogo['manual'];
  if (m is! String || m.isEmpty) return Future.value(false);
  final url = '${host.baseUrl}$m';
  return _cacheManual.putIfAbsent(url, () => _verificarManual(url));
}

Future<bool> _verificarManual(String url) async {
  final cliente = http.Client();
  try {
    final resp = await cliente
        .send(http.Request('GET', Uri.parse(url)))
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200 && resp.statusCode != 206) return false;
    List<int> inicio = [];
    await for (final pedaco
        in resp.stream.timeout(const Duration(seconds: 8))) {
      inicio = pedaco;
      break; // lê só o primeiro pedaço e cancela o download
    }
    if (inicio.isEmpty) return false;
    return inicio.first != 0x7B; // 0x7B = "{" (resposta de erro em JSON)
  } catch (_) {
    return false;
  } finally {
    cliente.close();
  }
}

/// Ícone de manual que só aparece se o arquivo existe.
class IconeManual extends StatelessWidget {
  final BatoceraHost host;
  final Map<String, dynamic> jogo;
  const IconeManual({super.key, required this.host, required this.jogo});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: manualExiste(host, jogo),
      builder: (context, snap) => snap.data == true
          ? const Icon(Icons.menu_book, size: 18)
          : const SizedBox(width: 18),
    );
  }
}

/// Mostra imagem vinda do Batocera (PNG, JPG ou SVG).
class ImagemRede extends StatefulWidget {
  final String url;
  final BoxFit fit;
  final String textoErro;
  const ImagemRede({
    super.key,
    required this.url,
    this.fit = BoxFit.contain,
    this.textoErro = '',
  });

  @override
  State<ImagemRede> createState() => _ImagemRedeState();
}

class _ImagemRedeState extends State<ImagemRede> {
  late Future<Uint8List?> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _baixar();
  }

  Future<Uint8List?> _baixar() async {
    try {
      final r = await http
          .get(Uri.parse(widget.url))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
      return r.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _futuro,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final bytes = snap.data;
        if (bytes == null) {
          return Center(
            child: Text(widget.textoErro,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54)),
          );
        }
        final inicio = String.fromCharCodes(bytes.take(400));
        if (inicio.contains('<svg')) {
          return SvgPicture.memory(bytes, fit: widget.fit);
        }
        return Image.memory(
          bytes,
          fit: widget.fit,
          errorBuilder: (_, __, ___) => Center(
            child: Text(widget.textoErro,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54)),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------
// Tela principal
// ---------------------------------------------------------------

class TelaPrincipal extends StatefulWidget {
  final BatoceraHost host;
  const TelaPrincipal({super.key, required this.host});

  @override
  State<TelaPrincipal> createState() => _TelaPrincipalState();
}

class _TelaPrincipalState extends State<TelaPrincipal> {
  List<Map<String, dynamic>>? _sistemas;
  Map<String, dynamic>? _jogo;
  String? _erro;
  bool _primeiraVez = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<Map<String, dynamic>?> _lerJogo() async {
    final r = await http
        .get(Uri.parse('${widget.host.baseUrl}/runningGame'))
        .timeout(const Duration(seconds: 20));
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes, allowMalformed: true));
      if (j is Map<String, dynamic> && j.containsKey('id')) return j;
    } catch (_) {
      // texto simples (ex.: "201 NO GAME RUNNING"): nenhum jogo em execução
    }
    return null;
  }

  Future<void> _carregar() async {
    setState(() {
      _erro = null;
      _sistemas = null;
    });
    try {
      final jogo = await _lerJogo();
      final s = await apiGet(widget.host, '/systems');
      final lista = (s as List)
          .cast<Map<String, dynamic>>()
          .where((x) =>
              x['visible']?.toString() != 'false' &&
              ((x['visibleGames'] as num?) ?? 0) > 0 &&
              !_sistemaOculto(x))
          .toList();
      if (!mounted) return;
      setState(() {
        _sistemas = lista;
        _jogo = jogo;
      });
      // Abre a ficha automaticamente só na primeira vez que a tela carrega
      if (_primeiraVez && jogo != null) {
        _primeiraVez = false;
        _abrirJogo(jogo);
      }
      _primeiraVez = false;
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = '$e');
    }
  }

  void _abrirJogo(Map<String, dynamic> jogo) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => TelaJogoDetalhe(host: widget.host, jogo: jogo)),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget corpo;
    if (_erro != null) {
      corpo = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Erro ao falar com o Batocera:\n$_erro',
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _carregar, child: const Text('Tentar de novo')),
            ],
          ),
        ),
      );
    } else if (_sistemas == null) {
      corpo = const Center(child: CircularProgressIndicator());
    } else {
      corpo = Column(
        children: [
          if (_jogo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.sports_esports, size: 32),
                  title: const Text('Jogando agora'),
                  subtitle: Text(
                      '${_jogo!['name']} (${_jogo!['systemName']})'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _abrirJogo(_jogo!),
                ),
              ),
            ),
          Expanded(
              child: _GradeSistemas(host: widget.host, sistemas: _sistemas!)),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: FutureBuilder<String?>(
          future: nomeDaMaquina(widget.host.ip),
          builder: (context, snap) {
            final nome = snap.data ?? '';
            if (nome.isEmpty) return Text(widget.host.ip);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(widget.host.ip,
                    style: const TextStyle(
                        fontSize: 12, color: Colors.white60)),
              ],
            );
          },
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _carregar),
        ],
      ),
      body: corpo,
      floatingActionButton: _sistemas == null
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.memory),
              label: const Text('Máquina'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => TelaMaquina(host: widget.host)),
              ).then((_) {
                if (mounted) setState(() {});
              }),
            ),
    );
  }
}

class _GradeSistemas extends StatelessWidget {
  final BatoceraHost host;
  final List<Map<String, dynamic>> sistemas;
  const _GradeSistemas({required this.host, required this.sistemas});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Escolha um sistema:'),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.5,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: sistemas.length,
            itemBuilder: (context, i) {
              final s = sistemas[i];
              final nome = s['name'].toString();
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => TelaJogos(host: host, sistema: s)),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      Expanded(
                        child: ImagemRede(
                          url: '${host.baseUrl}/systems/$nome/logo',
                          textoErro: s['fullname']?.toString() ?? nome,
                        ),
                      ),
                      Text('${s['visibleGames']} jogos',
                          style: const TextStyle(
                              color: Colors.black54, fontSize: 12)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------
// Lista de jogos de um sistema
// ---------------------------------------------------------------

class TelaJogos extends StatefulWidget {
  final BatoceraHost host;
  final Map<String, dynamic> sistema;
  const TelaJogos({super.key, required this.host, required this.sistema});

  @override
  State<TelaJogos> createState() => _TelaJogosState();
}

class _TelaJogosState extends State<TelaJogos> {
  late Future<List<Map<String, dynamic>>> _futuro;
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _futuro = _carregar();
  }

  Future<List<Map<String, dynamic>>> _carregar() async {
    final r =
        await apiGet(widget.host, '/systems/${widget.sistema['name']}/games');
    final lista = (r as List).cast<Map<String, dynamic>>().toList();
    lista.sort((a, b) => a['name']
        .toString()
        .toLowerCase()
        .compareTo(b['name'].toString().toLowerCase()));
    return lista;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 110,
        leading: TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Voltar'),
        ),
        title: Text(widget.sistema['fullname']?.toString() ?? ''),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar jogo',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _filtro = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _futuro,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('Erro: ${snap.error}'));
                }
                final jogos = snap.data!
                    .where((j) =>
                        j['name'].toString().toLowerCase().contains(_filtro))
                    .toList();
                if (jogos.isEmpty) {
                  return const Center(child: Text('Nenhum jogo encontrado'));
                }
                return ListView.builder(
                  itemCount: jogos.length,
                  itemBuilder: (context, i) {
                    final j = jogos[i];
                    final extra = [
                      _ano(j['releasedate']),
                      j['developer']?.toString() ?? '',
                    ].where((e) => e.isNotEmpty).join(' • ');
                    return ListTile(
                      title: Text(j['name'].toString()),
                      subtitle: extra.isEmpty ? null : Text(extra),
                      trailing: IconeManual(host: widget.host, jogo: j),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              TelaJogoDetalhe(host: widget.host, jogo: j),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------
// Ficha do jogo (usada no jogo em execução e na lista)
// ---------------------------------------------------------------

class TelaJogoDetalhe extends StatelessWidget {
  final BatoceraHost host;
  final Map<String, dynamic> jogo;
  const TelaJogoDetalhe({super.key, required this.host, required this.jogo});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 110,
        leading: TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Voltar'),
        ),
      ),
      body: FichaJogo(host: host, jogo: jogo),
    );
  }
}

class FichaJogo extends StatefulWidget {
  final BatoceraHost host;
  final Map<String, dynamic> jogo;
  const FichaJogo({super.key, required this.host, required this.jogo});

  @override
  State<FichaJogo> createState() => _FichaJogoState();
}

class _FichaJogoState extends State<FichaJogo> {
  late Future<bool> _temManual;

  static const _repositorios = <Map<String, String>>[
    {'nome': 'Internet Archive', 'tipo': 'archive'},
    {'nome': 'Replacement Docs (via Google)', 'tipo': 'site:replacementdocs.com'},
    {'nome': 'Games Database (via Google)', 'tipo': 'site:gamesdatabase.org'},
    {'nome': 'Google (qualquer site)', 'tipo': 'geral'},
  ];

  @override
  void initState() {
    super.initState();
    _temManual = manualExiste(widget.host, widget.jogo);
  }

  Future<void> _abrirManual(bool existe) async {
    if (existe) {
      await launchUrl(
          Uri.parse('${widget.host.baseUrl}${widget.jogo['manual']}'),
          mode: LaunchMode.externalApplication);
      return;
    }
    final buscar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Manual não encontrado'),
        content: const Text(
            'Não há manual deste jogo na rede local. Deseja buscar em um repositório online?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Não')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Buscar')),
        ],
      ),
    );
    if (buscar != true || !mounted) return;

    final escolhido = await showModalBottomSheet<Map<String, String>>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Onde buscar o manual?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (final r in _repositorios)
              ListTile(
                leading: const Icon(Icons.public),
                title: Text(r['nome']!),
                onTap: () => Navigator.pop(ctx, r),
              ),
          ],
        ),
      ),
    );
    if (escolhido == null) return;

    final nome = widget.jogo['name'].toString();
    final termo = Uri.encodeQueryComponent('$nome manual');
    final tipo = escolhido['tipo']!;
    String url;
    if (tipo == 'archive') {
      url = 'https://archive.org/search?query=$termo';
    } else if (tipo == 'geral') {
      url = 'https://www.google.com/search?q=$termo+pdf';
    } else {
      url =
          'https://www.google.com/search?q=$termo+${Uri.encodeQueryComponent(tipo)}';
    }
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final jogo = widget.jogo;
    final host = widget.host;
    final linhas = <MapEntry<String, String>>[
      MapEntry('Sistema', jogo['systemName']?.toString() ?? ''),
      MapEntry('Ano', _ano(jogo['releasedate'])),
      MapEntry('Desenvolvedora', jogo['developer']?.toString() ?? ''),
      MapEntry('Publicadora', jogo['publisher']?.toString() ?? ''),
      MapEntry('Gênero', jogo['genre']?.toString() ?? ''),
      MapEntry('Jogadores', jogo['players']?.toString() ?? ''),
      MapEntry('Nota', _nota(jogo['rating'])),
      MapEntry('Partidas', jogo['playcount']?.toString() ?? ''),
      MapEntry('Tempo jogado', _tempo(jogo['gametime'])),
    ].where((e) => e.value.isNotEmpty).toList();


    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CarrosselMidia(host: host, jogo: jogo),
        const SizedBox(height: 16),
        Text(jogo['name'].toString(),
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        FutureBuilder<bool>(
          future: _temManual,
          builder: (context, snap) {
            final verificando = snap.connectionState != ConnectionState.done;
            final existe = snap.data == true;
            return FilledButton.icon(
              onPressed: verificando ? null : () => _abrirManual(existe),
              icon: const Icon(Icons.menu_book),
              label: Text(verificando
                  ? 'Verificando manual...'
                  : (existe ? 'Abrir manual' : 'Buscar manual')),
            );
          },
        ),
        const SizedBox(height: 16),
        for (final e in linhas)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(e.key,
                      style: const TextStyle(color: Colors.white60)),
                ),
                Expanded(child: Text(e.value)),
              ],
            ),
          ),
        if ((jogo['desc']?.toString() ?? '').isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(jogo['desc'].toString()),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

// ---------------------------------------------------------------
// Informações da máquina (provisória)
// ---------------------------------------------------------------

class TelaMaquina extends StatefulWidget {
  final BatoceraHost host;
  const TelaMaquina({super.key, required this.host});

  @override
  State<TelaMaquina> createState() => _TelaMaquinaState();
}

class _TelaMaquinaState extends State<TelaMaquina> {
  final _storage = const FlutterSecureStorage();
  List<MapEntry<String, String>> _dados = [];
  String? _erro;
  bool _carregando = true;

  static const _nomes = <String, String>{
    'Model': 'Modelo',
	'Hostname': 'Nome da máquina',
    'System': 'Sistema',
    'Architecture': 'Arquitetura',
    'Board': 'Placa',
    'CPU Threads': 'Threads da CPU',
    'CPU Max Frequency': 'Frequência máxima',
    'Temperature': 'Temperatura',
    'Available Memory': 'Memória disponível',
    'Display Resolution': 'Resolução da tela',
    'Display Refresh Rate': 'Taxa de atualização',
    'Data Partition Format': 'Formato da partição',
    'Data Partition Available Space': 'Espaço livre',
    'Network IP Address': 'Endereço IP',
    'Battery': 'Bateria',
    'Wireless Controller': 'Controle sem fio',
    'Versão do Batocera': 'Versão do Batocera',
    'Tempo ligado': 'Tempo ligado',
	'CPU Model': 'Processador',
    'CPU Features': 'Recursos da CPU',
    'CPU X86-64 version': 'Nível x86-64',
    'Display Server': 'Servidor gráfico',
    'Display Compositor': 'Compositor',
    'Display Output': 'Saída de vídeo',
  };

  String get _chave => 'ssh_${widget.host.ip}';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<String?> _pedirSenha() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Senha SSH do Batocera'),
        content: TextField(
          controller: c,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Senha do usuário root'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('Entrar')),
        ],
      ),
    );
  }

  Future<void> _carregar({bool trocarSenha = false}) async {
    setState(() {
      _carregando = true;
      _erro = null;
    });

    String? senha = trocarSenha ? null : await _storage.read(key: _chave);
    if (senha == null || senha.isEmpty) {
      senha = await _pedirSenha();
      if (!mounted) return;
      if (senha == null || senha.isEmpty) {
        setState(() {
          _carregando = false;
          _erro = 'Senha não informada.';
        });
        return;
      }
    }

    final senhaFinal = senha;
    SSHClient? cliente;
    try {
      final socket = await SSHSocket.connect(widget.host.ip, 22,
          timeout: const Duration(seconds: 8));
      cliente = SSHClient(socket,
          username: 'root', onPasswordRequest: () => senhaFinal);
      final saida = await cliente.run(
          r'[ -S /var/run/sway-ipc.0.sock ] && export SWAYSOCK=/var/run/sway-ipc.0.sock WAYLAND_DISPLAY=wayland-1 XDG_RUNTIME_DIR=/var/run; echo "Hostname: $(hostname)"; batocera-info; echo "Versão do Batocera: $(batocera-version)"; echo "Tempo ligado: $(cut -d. -f1 /proc/uptime)"',
          stderr: false);
      final texto = utf8.decode(saida);
      await _storage.write(key: _chave, value: senhaFinal);

      final lista = <MapEntry<String, String>>[];
      for (final linha in texto.split('\n')) {
        var l = linha.trim();
        if (l.isEmpty) continue;
        if (l.contains('CPU Threads:')) {
          l = 'CPU Threads:${l.split('CPU Threads:').last}';
        }
        final i = l.indexOf(':');
        if (i <= 0) continue;
        final k = l.substring(0, i).trim();
        var v = l.substring(i + 1).trim();
        if (v.isEmpty) continue;
        if (k == 'Hostname') registrarNomeDaMaquina(widget.host.ip, v);
        // ignora mensagens de erro e linhas que não são "campo: valor"
        if (l.contains('[ERROR]') || !RegExp(r'^[A-Za-z]').hasMatch(k)) continue;
        // ignora valores que só trazem a unidade (ex.: "Hz")
        if ((k == 'Display Refresh Rate' || k == 'Display Resolution') &&
            !RegExp(r'\d').hasMatch(v)) {
          continue;
        }
        if (k == 'Tempo ligado') {
          final seg = int.tryParse(v);
          if (seg == null) continue;
          final d = seg ~/ 86400;
          final h = (seg % 86400) ~/ 3600;
          final m = (seg % 3600) ~/ 60;
          v = [
            if (d > 0) '${d}d',
            if (d > 0 || h > 0) '${h}h',
            '${m}min',
          ].join(' ');
        }
        lista.add(MapEntry(_nomes[k] ?? k, v));
      }
      if (!mounted) return;
      setState(() {
        _dados = lista;
        _carregando = false;
      });
    } on SSHAuthFailError {
      await _storage.delete(key: _chave);
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Senha incorreta.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível conectar por SSH:\n$e';
      });
    } finally {
      cliente?.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 110,
        leading: TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Voltar'),
        ),
        title: const Text('Máquina'),
        actions: [
          IconButton(
            tooltip: 'Trocar senha',
            icon: const Icon(Icons.key),
            onPressed: _carregando ? null : () => _carregar(trocarSenha: true),
          ),
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_erro!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(
                            onPressed: () => _carregar(trocarSenha: true),
                            child: const Text('Tentar de novo')),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final e in _dados)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 150,
                              child: Text(e.key,
                                  style:
                                      const TextStyle(color: Colors.white60)),
                            ),
                            Expanded(child: Text(e.value)),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}
// ---------------------------------------------------------------
// Carrossel de imagens do jogo (image, marquee, thumbnail)
// ---------------------------------------------------------------

String? _extensao(Uint8List b) {
  if (b.length < 12) return null;
  if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
    return 'png';
  }
  if (b[0] == 0xFF && b[1] == 0xD8) return 'jpg';
  if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) return 'gif';
  if (b[0] == 0x52 &&
      b[1] == 0x49 &&
      b[2] == 0x46 &&
      b[3] == 0x46 &&
      b[8] == 0x57 &&
      b[9] == 0x45 &&
      b[10] == 0x42 &&
      b[11] == 0x50) {
    return 'webp';
  }
  final ini = String.fromCharCodes(b.take(400));
  if (ini.contains('<svg')) return 'svg';
  return null;
}

String _nomeArquivo(String s) {
  final l = s
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return l.isEmpty ? 'jogo' : l;
}

class _Slide {
  final String titulo;
  final String chave;
  final Uint8List bytes;
  const _Slide(this.titulo, this.chave, this.bytes);
}

class CarrosselMidia extends StatefulWidget {
  final BatoceraHost host;
  final Map<String, dynamic> jogo;
  const CarrosselMidia({super.key, required this.host, required this.jogo});

  @override
  State<CarrosselMidia> createState() => _CarrosselMidiaState();
}

class _CarrosselMidiaState extends State<CarrosselMidia> {
  late Future<List<_Slide>> _futuro;
  final PageController _pc = PageController();
  int _pagina = 0;

  // Ordem do carrossel: troque a ordem destas linhas para mudar a sequência
  static const _tipos = [
    ['image', 'Game'],
    ['marquee', 'Logo'],
    ['thumbnail', 'Poster'],
  ];

  @override
  void initState() {
    super.initState();
    _futuro = _carregar();
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<_Slide?> _baixar(String chave, String titulo) async {
    final caminho = widget.jogo[chave];
    if (caminho is! String || caminho.isEmpty) return null;
    try {
      final r = await http
          .get(Uri.parse('${widget.host.baseUrl}$caminho'))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
      if (_extensao(r.bodyBytes) == null) return null;
      return _Slide(titulo, chave, r.bodyBytes);
    } catch (_) {
      return null;
    }
  }

  Future<List<_Slide>> _carregar() async {
    final r = await Future.wait([
      for (final t in _tipos) _baixar(t[0], t[1]),
    ]);
    final lista = <_Slide>[];
    for (final s in r) {
      if (s == null) continue;
      if (lista.any((o) => listEquals(o.bytes, s.bytes))) continue;
      lista.add(s);
    }
    return lista;
  }

  Future<void> _opcoes(_Slide s) async {
    HapticFeedback.mediumImpact();
    final salvar = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Salvar imagem na galeria'),
              onTap: () => Navigator.pop(ctx, true),
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancelar'),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ),
    );
    if (salvar == true) await _salvar(s);
  }

  Future<void> _salvar(_Slide s) async {
    final msg = ScaffoldMessenger.of(context);
    final ext = _extensao(s.bytes);
    if (ext == null || ext == 'svg') {
      msg.showSnackBar(const SnackBar(
          content: Text('Formato não suportado para salvar na galeria.')));
      return;
    }
    try {
      if (!await Gal.hasPermission(toAlbum: true)) {
		if (!await Gal.requestPermission(toAlbum: true)) {
          msg.showSnackBar(const SnackBar(
              content: Text('Sem permissão para salvar na galeria.')));
          return;
        }
      }
      final dir = await getTemporaryDirectory();
      final nome =
          '${_nomeArquivo(widget.jogo['name'].toString())}_${s.chave}.$ext';
      final arq = File('${dir.path}/$nome');
      await arq.writeAsBytes(s.bytes);
      await Gal.putImage(arq.path, album: 'Batocera RGI');
      try {
        await arq.delete();
      } catch (_) {}
      msg.showSnackBar(const SnackBar(
          content: Text('Imagem salva na galeria (álbum Batocera RGI).')));
    } catch (e) {
      msg.showSnackBar(SnackBar(content: Text('Não foi possível salvar: $e')));
    }
  }

  Widget _imagem(_Slide s) {
    if (_extensao(s.bytes) == 'svg') {
      return SvgPicture.memory(s.bytes, fit: BoxFit.contain);
    }
    return Image.memory(
      s.bytes,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Center(child: Text('Sem imagem')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caixa = BoxDecoration(
      color: Colors.white10,
      borderRadius: BorderRadius.circular(12),
    );
    return FutureBuilder<List<_Slide>>(
      future: _futuro,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Container(
            height: 240,
            decoration: caixa,
            child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final slides = snap.data ?? [];
        if (slides.isEmpty) {
          return Container(
            height: 240,
            decoration: caixa,
            child: const Center(child: Text('Sem imagem')),
          );
        }
        return Column(
          children: [
            Container(
              height: 240,
              decoration: caixa,
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _pc,
                    itemCount: slides.length,
                    onPageChanged: (i) => setState(() => _pagina = i),
                    itemBuilder: (context, i) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPress: () => _opcoes(slides[i]),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: _imagem(slides[i]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(slides[_pagina].titulo,
                          style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (slides.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _pagina ? 18 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _pagina ? Colors.white : Colors.white30,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 4),
            const Text('Toque e segure na imagem para salvar',
                style: TextStyle(fontSize: 12, color: Colors.white54)),
          ],
        );
      },
    );
  }
}
/// Sistemas que não devem aparecer na grade
bool _sistemaOculto(Map<String, dynamic> s) {
  final nome = (s['name'] ?? '').toString().toLowerCase();
  final completo = (s['fullname'] ?? '').toString().toLowerCase();
  return nome == 'imageviewer' ||
      nome.contains('imageviewer') ||
      completo.contains('Screenshots');
}