import 'dart:convert';
import 'package:http/http.dart' as http;

class CategoriaApi {
  final int id;
  final String nome;

  const CategoriaApi({required this.id, required this.nome});
}

Future<List<CategoriaApi>> buscarCategorias() async {
  const baseUrl = String.fromEnvironment('API_BASE_URL');

  if (baseUrl.isEmpty) {
    throw StateError('API_BASE_URL não foi configurada.');
  }

  final url = Uri.parse(baseUrl).resolve('/api/categorias');
  final resposta = await http.get(url).timeout(const Duration(seconds: 10));

  if (resposta.statusCode != 200) {
    throw http.ClientException('Erro HTTP ${resposta.statusCode}', url);
  }

  final lista = jsonDecode(utf8.decode(resposta.bodyBytes)) as List<dynamic>;

  return lista.map((item) {
    final dados = item as Map<String, dynamic>;
    return CategoriaApi(
      id: dados['id'] as int,
      nome: dados['nome'] as String,
    );
  }).toList();
}