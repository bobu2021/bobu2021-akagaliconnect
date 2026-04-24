import 'package:cloud_firestore/cloud_firestore.dart';

class TaskModel {
  final String id;
  final String title;
  final String description;
  final String assignedBy; // Cell/Village Leader's ID
  final String assignedByName;
  final String assignedTo; // Subordinate's ID
  final String assignedToName;
  final String status; // pending, in-progress, completed, rejected, escalated
  final String? feedback;
  final DateTime createdAt;
  final DateTime? dueDate;
  final DateTime? completedAt;
  final String? escalatedReason;
  final DateTime? escalatedAt;
  final String district;
  final String sector;
  final String cell;
  final String? village;

  TaskModel({
    required this.id,
    required this.title,
    required this.description,
    required this.assignedBy,
    required this.assignedByName,
    required this.assignedTo,
    required this.assignedToName,
    required this.status,
    this.feedback,
    required this.createdAt,
    this.dueDate,
    this.completedAt,
    this.escalatedReason,
    this.escalatedAt,
    required this.district,
    required this.sector,
    required this.cell,
    this.village,
  });

  /// Convert model to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'assignedBy': assignedBy,
      'assignedByName': assignedByName,
      'assignedTo': assignedTo,
      'assignedToName': assignedToName,
      'status': status,
      'feedback': feedback,
      'createdAt': createdAt,
      'dueDate': dueDate,
      'completedAt': completedAt,
      'escalatedReason': escalatedReason,
      'escalatedAt': escalatedAt,
      'district': district,
      'sector': sector,
      'cell': cell,
      'village': village,
    };
  }

  /// Create model from Firestore document
  static TaskModel fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TaskModel(
      id: doc.id,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      assignedBy: data['assignedBy'] ?? '',
      assignedByName: data['assignedByName'] ?? '',
      assignedTo: data['assignedTo'] ?? '',
      assignedToName: data['assignedToName'] ?? '',
      status: data['status'] ?? 'pending',
      feedback: data['feedback'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      dueDate: (data['dueDate'] as Timestamp?)?.toDate(),
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
      escalatedReason: data['escalatedReason'],
      escalatedAt: (data['escalatedAt'] as Timestamp?)?.toDate(),
      district: data['district'] ?? '',
      sector: data['sector'] ?? '',
      cell: data['cell'] ?? '',
      village: data['village'],
    );
  }

  /// Copy with modified fields
  TaskModel copyWith({
    String? status,
    String? feedback,
    DateTime? completedAt,
  }) {
    return TaskModel(
      id: id,
      title: title,
      description: description,
      assignedBy: assignedBy,
      assignedByName: assignedByName,
      assignedTo: assignedTo,
      assignedToName: assignedToName,
      status: status ?? this.status,
      feedback: feedback ?? this.feedback,
      createdAt: createdAt,
      dueDate: dueDate,
      completedAt: completedAt ?? this.completedAt,
      district: district,
      sector: sector,
      cell: cell,
      village: village,
    );
  }
}
