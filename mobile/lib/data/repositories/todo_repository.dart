import 'package:icephone_mobile/data/models/todo_models.dart';

abstract class ITodoRepository {
  Future<TodoSummary> getTodos({
    String status = 'pending',
    String? order,
  });
}
