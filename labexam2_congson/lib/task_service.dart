import 'package:cloud_firestore/cloud_firestore.dart';

class TaskService {
  final CollectionReference<Map<String, dynamic>> _tasks =
      FirebaseFirestore.instance.collection('tasks');

  Stream<QuerySnapshot<Map<String, dynamic>>> getTasks() {
    return _tasks.orderBy('createdAt').snapshots();
  }

  /// CREATE: adds a new task document with an auto-generated ID.
  Future<void> addTask(String title) {
    return _tasks.add({
      'title': title,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// UPDATE: changes the title of an existing task.
  Future<void> updateTask(String id, String title) {
    return _tasks.doc(id).update({
      'title': title,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// DELETE: removes the task document permanently.
  Future<void> deleteTask(String id) {
    return _tasks.doc(id).delete();
  }
}