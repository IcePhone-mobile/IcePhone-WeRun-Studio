import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/todo_models.dart';
import 'package:icephone_mobile/data/repositories/todo_repository.dart';

class HttpTodoRepository implements ITodoRepository {
  HttpTodoRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient.instance;

  final ApiClient _apiClient;

  @override
  Future<TodoSummary> getTodos({
    String status = 'pending',
    String? order,
  }) async {
    final data = await _apiClient.get(
      '/api/todos',
      queryParams: <String, dynamic>{
        'status': status,
        if (order != null && order.isNotEmpty) 'order': order,
      },
    );
    return TodoSummary.fromJson(Map<String, dynamic>.from(data as Map));
  }
}
