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

/// Retorna os prefixos de rede do aparelho, ex.: "192.168.68"
Future<List<String>> prefixosDeRede() async {
  final prefixos = <String>{};
  final interfaces =
      await NetworkInterface.list(type: InternetAddressType.IPv4);
  for (final iface in interfaces) {
    for (final addr in iface.addresses) {
      final p = addr.address.split('.');
      if (p.length == 4 && !addr.isLoopback) {
        prefixos.add('${p[0]}.${p[1]}.${p[2]}');
      }
    }
  }
  return prefixos.toList();
}

/// Testa se o IP responde como um Batocera (EmulationStation Web Services).
Future<BatoceraHost?> testarIp(String ip) async {
  try {
    final s = await Socket.connect(ip, kPorta,
        timeout: const Duration(milliseconds: 2000));
    s.destroy();
  } catch (_) {
    return null;
  }
  try {
    final r = await http
        .get(Uri.parse('http://$ip:$kPorta/runningGame'))
        .timeout(const Duration(seconds: 3));
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    if (j is Map && (j.containsKey('msg') || j.containsKey('id'))) {
      return BatoceraHost(ip);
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
      _status = 'Procurando na rede...';
    });

    // 1) IPs que já funcionaram antes
    final p = await SharedPreferences.getInstance();
    final salvos = p.getStringList('ips') ?? [];
    final r0 = await Future.wait([for (final ip in salvos) testarIp(ip)]);
    for (final h in r0) {
      if (h != null && mounted) setState(() => _achados.add(h));
    }

    // 2) Varredura da rede
    final prefixos = await prefixosDeRede();
    if (prefixos.isEmpty) {
      setState(() {
        _buscando = false;
        _status = 'Nenhuma rede encontrada. O celular está no Wi-Fi?';
      });
      return;
    }
    if (mounted) {
      setState(() => _status = 'Varrendo: ${prefixos.join(", ")}');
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
    setState(() => _status = 'Testando $ip...');
    final h = await testarIp(ip);
    if (!mounted) return;
    if (h == null) {
      setState(() => _status = 'Não encontrei um Batocera em $ip.');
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
    );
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
                  ListTile(
                    leading: const Icon(Icons.videogame_asset),
                    title: Text(h.ip),
                    subtitle: const Text('Batocera em execução'),
                    onTap: () => _abrir(h),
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