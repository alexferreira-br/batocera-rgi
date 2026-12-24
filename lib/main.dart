import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'telas.dart';

const int kPorta = 1234;

void main() => runApp(const BatoceraApp());

class BatoceraApp extends StatelessWidget {
  const BatoceraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Batocera Remote Game Info',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const TelaDescoberta(),
    );
  }
}

class BatoceraHost {
  final String ip;
  const BatoceraHost(this.ip);
  String get baseUrl => 'http://$ip:$kPorta';
}

/// Situação da conexão do aparelho
enum SituacaoRede { wifi, soMovel, semRede }

class InfoRede {
  final SituacaoRede situacao;
  final List<String> prefixosWifi;
  const InfoRede(this.situacao, this.prefixosWifi);
}

/// No Android, o Wi-Fi aparece como "wlan0" (ou "wlan1"...)
bool _ehInterfaceWifi(String nome) =>
    RegExp(r'^wlan\d*$').hasMatch(nome.toLowerCase());

/// Nomes que o Android usa para os dados móveis (rmnet0, rmnet_data0, ccmni0...)
bool _ehInterfaceMovel(String nome) => RegExp(
        r'^(v4-)?(rmnet|ccmni|pdp|ppp|wwan|ccinet|seth)',
        caseSensitive: false)
    .hasMatch(nome);

/// Lê as conexões do aparelho. Só o Wi-Fi conta para a busca.
/// Só diz "dados móveis" quando reconhece uma interface de operadora.
Future<InfoRede> lerRede() async {
  final wifi = <String>{};
  var movel = false;
  final interfaces = await NetworkInterface.list(
      includeLoopback: false, includeLinkLocal: false);
  for (final iface in interfaces) {
    for (final addr in iface.addresses) {
      if (addr.isLoopback || addr.isLinkLocal) continue;
      if (_ehInterfaceWifi(iface.name)) {
        if (addr.type == InternetAddressType.IPv4) {
          final p = addr.address.split('.');
          if (p.length == 4) wifi.add('${p[0]}.${p[1]}.${p[2]}');
        }
      } else if (_ehInterfaceMovel(iface.name)) {
        movel = true;
      }
    }
  }
  if (wifi.isNotEmpty) return InfoRede(SituacaoRede.wifi, wifi.toList());
  return InfoRede(movel ? SituacaoRede.soMovel : SituacaoRede.semRede, []);
}

/// Confere se o texto é um endereço IPv4 válido (ex.: 192.168.68.126)
bool ipValido(String ip) {
  final m = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$')
      .firstMatch(ip);
  if (m == null) return false;
  for (var i = 1; i <= 4; i++) {
    if (int.parse(m.group(i)!) > 255) return false;
  }
  return true;
}

/// Aceita só endereços de rede local (privados): 10.x, 172.16-31.x e 192.168.x
bool ipDeRedeLocal(String ip) {
  if (!ipValido(ip)) return false;
  final o = ip.split('.').map(int.parse).toList();
  if (o[0] == 10) return true;
  if (o[0] == 192 && o[1] == 168) return true;
  if (o[0] == 172 && o[1] >= 16 && o[1] <= 31) return true;
  return false;
}

/// Diz se a resposta de /runningGame vem de um Batocera.
/// Aceita JSON ({"msg":...} ou jogo com "id") e o texto simples "201 NO GAME RUNNING".
bool respostaDeBatocera(String txt) {
  if (txt.toUpperCase().contains('NO GAME RUNNING')) return true;
  try {
    final j = jsonDecode(txt);
    return j is Map && (j.containsKey('msg') || j.containsKey('id'));
  } catch (_) {
    return false;
  }
}

/// Testa se o IP responde como um Batocera (EmulationStation Web Services).
/// Com manual = true, espera mais (útil em máquinas lentas, como o Pi 3).
Future<BatoceraHost?> testarIp(String ip, {bool manual = false}) async {
  try {
    final s = await Socket.connect(ip, kPorta,
        timeout: Duration(milliseconds: manual ? 5000 : 2000));
    s.destroy();
  } catch (_) {
    return null;
  }
  try {
    final r = await http
        .get(Uri.parse('http://$ip:$kPorta/runningGame'))
        .timeout(Duration(seconds: manual ? 15 : 6));
    final txt = utf8.decode(r.bodyBytes, allowMalformed: true);
    if (respostaDeBatocera(txt)) return BatoceraHost(ip);
  } catch (_) {}
  return null;
}

/// Explica por que um IP não foi aceito como Batocera (para a mensagem de erro)
Future<String> diagnosticarIp(String ip) async {
  try {
    final s = await Socket.connect(ip, kPorta,
        timeout: const Duration(seconds: 5));
    s.destroy();
  } on SocketException catch (e) {
    final m = e.osError?.message ?? e.message;
    return 'Não consegui abrir a porta $kPorta em $ip ($m). '
        'Confira se o celular está no mesmo Wi-Fi e se o Android não está bloqueando a rede local.';
  } catch (e) {
    return 'Erro ao conectar em $ip: $e';
  }
  try {
    final r = await http
        .get(Uri.parse('http://$ip:$kPorta/runningGame'))
        .timeout(const Duration(seconds: 15));
    final txt = utf8.decode(r.bodyBytes, allowMalformed: true);
    final ini = txt.length > 80 ? txt.substring(0, 80) : txt;
    return 'A porta responde, mas a resposta não parece do Batocera '
        '(HTTP ${r.statusCode}): $ini';
  } on TimeoutException {
    return '$ip aceitou a conexão, mas demorou demais para responder.';
  } catch (e) {
    return 'Erro ao ler a resposta de $ip: $e';
  }
}

// ---------------------------------------------------------------
// Nome (hostname) das máquinas
// ---------------------------------------------------------------

final Map<String, Future<String?>> _cacheNomes = {};

Future<String?> lerHostname(String ip) async {
  final p = await SharedPreferences.getInstance();
  return p.getString('host_$ip');
}

Future<void> salvarHostname(String ip, String nome) async {
  final p = await SharedPreferences.getInstance();
  await p.setString('host_$ip', nome);
}

/// Usado pela tela Máquina: guarda o nome exato lido por SSH
Future<void> registrarNomeDaMaquina(String ip, String nome) async {
  _cacheNomes[ip] = Future.value(nome);
  await salvarHostname(ip, nome);
}

/// Nome da máquina para mostrar na lista (null se não for possível descobrir)
Future<String?> nomeDaMaquina(String ip) =>
    _cacheNomes.putIfAbsent(ip, () => _descobrirNome(ip));

Future<String?> _descobrirNome(String ip) async {
  var auto = await _nomeNetbios(ip);
  auto ??= await _nomeDns(ip);
  final salvo = await lerHostname(ip);
  if (auto == null || auto.isEmpty) return salvo;
  if (salvo != null && salvo.toLowerCase() == auto.toLowerCase()) {
    return salvo;
  }
  await salvarHostname(ip, auto);
  return auto;
}

/// DNS reverso (depende do roteador)
Future<String?> _nomeDns(String ip) async {
  try {
    final r = await InternetAddress(ip)
        .reverse()
        .timeout(const Duration(seconds: 2));
    final h = r.host;
    if (h.isEmpty || h == ip) return null;
    return h.split('.').first;
  } catch (_) {
    return null;
  }
}

/// Consulta de nome NetBIOS (UDP 137), o mesmo serviço que o Windows usa
Future<String?> _nomeNetbios(String ip) async {
  RawDatagramSocket? sock;
  try {
    final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    sock = s;
    final pedido = <int>[
      0x12, 0x34, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x20,
      ...'CK${'A' * 30}'.codeUnits,
      0x00, 0x00, 0x21, 0x00, 0x01,
    ];
    final resposta = Completer<String?>();
    final sub = s.listen((evento) {
      if (evento != RawSocketEvent.read) return;
      final d = s.receive();
      if (d == null || resposta.isCompleted) return;
      resposta.complete(_lerNomeNetbios(d.data));
    });
    s.send(pedido, InternetAddress(ip), 137);
    final nome = await resposta.future
        .timeout(const Duration(seconds: 2), onTimeout: () => null);
    await sub.cancel();
    return nome;
  } catch (_) {
    return null;
  } finally {
    sock?.close();
  }
}

String? _lerNomeNetbios(List<int> d) {
  try {
    var i = 12;
    if (d[i] == 0xC0) {
      i += 2;
    } else {
      i += 1 + d[i] + 1;
    }
    i += 10;
    final n = d[i];
    i += 1;
    for (var k = 0; k < n; k++) {
      final nome = String.fromCharCodes(d.sublist(i, i + 15)).trim();
      final sufixo = d[i + 15];
      final flags = (d[i + 16] << 8) | d[i + 17];
      final grupo = (flags & 0x8000) != 0;
      i += 18;
      if (sufixo == 0x00 && !grupo && nome.isNotEmpty) {
        return nome.toLowerCase();
      }
    }
  } catch (_) {}
  return null;
}

class TelaDescoberta extends StatefulWidget {
  const TelaDescoberta({super.key});

  @override
  State<TelaDescoberta> createState() => _TelaDescobertaState();
}

class _TelaDescobertaState extends State<TelaDescoberta> {
  final List<BatoceraHost> _achados = [];
  final TextEditingController _ipManual = TextEditingController();
  bool _buscando = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _ipManual.dispose();
    super.dispose();
  }

  Future<void> _limparSalvosEBuscar() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('ips');
    _buscar();
  }

  Future<void> _salvarIp(String ip) async {
    final p = await SharedPreferences.getInstance();
    final lista = p.getStringList('ips') ?? [];
    if (!lista.contains(ip)) {
      lista.add(ip);
      await p.setStringList('ips', lista);
    }
  }

  Future<void> _buscar() async {
    setState(() {
      _buscando = true;
      _achados.clear();
      _status = 'Buscando na rede...';
    });

    // 0) A busca só acontece no Wi-Fi
    final rede = await lerRede();
    if (rede.situacao != SituacaoRede.wifi) {
      if (!mounted) return;
      setState(() {
        _buscando = false;
        _status = 'Para fazer a busca, é necessário que o aparelho esteja '
            'conectado a uma rede Wi-Fi local. Conecte-o ao Wi-Fi e toque no '
            'ícone de atualizar (seta circular), no canto superior direito, '
            'para refazer a busca.';
      });
      return;
    }

    // 1) IPs que já funcionaram antes
    final p = await SharedPreferences.getInstance();
    final salvos = p.getStringList('ips') ?? [];
    final r0 = await Future.wait([for (final ip in salvos) testarIp(ip)]);
    for (final h in r0) {
      if (h != null && mounted) setState(() => _achados.add(h));
    }

    // 2) Busca na rede Wi-Fi
    final prefixos = rede.prefixosWifi;
    if (mounted) {
      setState(() => _status =
          'Buscando em: ${prefixos.map((e) => "$e.x").join(", ")}');
    }

    for (final prefixo in prefixos) {
      for (var inicio = 1; inicio <= 254; inicio += 32) {
        final fim = (inicio + 31 > 254) ? 254 : inicio + 31;
        final lote = [
          for (var i = inicio; i <= fim; i++) testarIp('$prefixo.$i')
        ];
        final resultados = await Future.wait(lote);
        for (final h in resultados) {
          if (h != null && mounted && !_achados.any((a) => a.ip == h.ip)) {
            setState(() => _achados.add(h));
            _salvarIp(h.ip);
          }
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _buscando = false;
      _status = _achados.isEmpty
          ? 'Nenhum Batocera encontrado. Redes verificadas: '
              '${prefixos.map((e) => "$e.x").join(", ")}. Digite o IP abaixo.'
          : '';
    });
  }

  Future<void> _conectarManual() async {
    final ip = _ipManual.text.trim();
    if (ip.isEmpty) return;

    if (!ipValido(ip)) {
      setState(() => _status =
          'Digite um endereço IP válido, por exemplo 192.168.68.126.');
      return;
    }
    if (!ipDeRedeLocal(ip)) {
      setState(() => _status =
          'O endereço $ip não é de uma rede local. Digite o IP do Batocera '
          'na sua rede, que começa com 192.168, 10 ou 172.16 a 172.31.');
      return;
    }

    setState(() => _status = 'Verificando a rede...');
    final rede = await lerRede();
    if (!mounted) return;
    if (rede.situacao != SituacaoRede.wifi) {
      setState(() {
        _status = 'Para conectar, é necessário que o aparelho esteja '
            'conectado a uma rede Wi-Fi local. Conecte-o ao Wi-Fi e tente '
            'de novo.';
      });
      return;
    }

    setState(() => _status = 'Testando $ip...');
    final h = await testarIp(ip, manual: true);
    if (!mounted) return;
    if (h == null) {
      final motivo = await diagnosticarIp(ip);
      if (!mounted) return;
      setState(() => _status = motivo);
    } else {
      setState(() => _status = '');
      _abrir(h);
    }
  }

  void _abrir(BatoceraHost h) {
    _salvarIp(h.ip);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TelaPrincipal(host: h)),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Batocera na rede'),
        actions: [
          IconButton(
            tooltip: 'Esquecer IPs salvos e buscar de novo',
            icon: const Icon(Icons.delete_sweep),
            onPressed: _buscando ? null : _limparSalvosEBuscar,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _buscando ? null : _buscar,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_buscando) const LinearProgressIndicator(),
          if (_status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_status),
            ),
          Expanded(
            child: ListView(
              children: [
                for (final h in _achados)
                  FutureBuilder<String?>(
                    future: nomeDaMaquina(h.ip),
                    builder: (context, snap) {
                      final nome = snap.data ?? '';
                      final temNome = nome.isNotEmpty;
                      return ListTile(
                        leading: const Icon(Icons.videogame_asset),
                        title: Text(temNome ? nome : h.ip),
                        subtitle: Text(temNome
                            ? '${h.ip} • Batocera em execução'
                            : 'Batocera em execução'),
                        onTap: () => _abrir(h),
                      );
                    },
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ipManual,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'IP manual (ex.: 192.168.68.126)',
                      labelStyle: TextStyle(fontSize: 13),
                      floatingLabelStyle: TextStyle(fontSize: 16),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _conectarManual,
                  child: const Text('Conectar'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}