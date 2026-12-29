import 'dart:convert';

import '../models/auth_models.dart';
import 'api_client.dart';

class CategoriaApi {
  final int id;
  final String nome;

  const CategoriaApi({required this.id, required this.nome});
}

// Retrieves categories using the shared HTTP client.
Future<List<CategoriaApi>> buscarCategorias(ApiClient apiClient) async {
  final response = await apiClient.get('/api/categorias');

  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));

    // Validates the response structure.
    if (decoded is! List) {
      throw const ApiException(
        message: 'Formato inválido na resposta de categorias.',
      );
    }

    return decoded.map<CategoriaApi>((item) {
      // Validates each category and its required fields.
      if (item is! Map<String, dynamic> ||
          item['id'] is! int ||
          item['nome'] is! String) {
        throw const ApiException(
          message: 'Dados inválidos na resposta de categorias.',
        );
      }

      return CategoriaApi(id: item['id'] as int, nome: item['nome'] as String);
    }).toList();
  } on FormatException {
    throw const ApiException(
      message: 'Não foi possível interpretar a resposta de categorias.',
    );
  }
}
