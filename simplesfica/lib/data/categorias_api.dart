import 'dart:convert';
import 'api_client.dart';

class CategoriaApi {
  final int id;
  final String nome;

  const CategoriaApi({required this.id, required this.nome});
}

Future<List<CategoriaApi>> buscarCategorias() async {
  final apiClient = ApiClient();

  final response = await apiClient
      .get('/api/categorias')
      .whenComplete(apiClient.close);

  final lista = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;

  return lista.map((item) {
    final dados = item as Map<String, dynamic>;
    return CategoriaApi(
      id: dados['id'] as int,
      nome: dados['nome'] as String,
    );
  }).toList();
}