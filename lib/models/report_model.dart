import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/theme.dart';

class ReportModel {
  final String reportId;
  final String citizenId;
  final String citizenName;
  final String citizenPhone;
  final String category;
  final String title;
  final String description;
  final List<String> imageUrls;
  final Map<String, dynamic> location;
  final String currentLevel;
  final String status;
  final String priority;
  final String assignedTo;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? resolvedAt;
  final List<Map<String, dynamic>> escalationHistory;

  ReportModel({
    required this.reportId,
    required this.citizenId,
    required this.citizenName,
    required this.citizenPhone,
    required this.category,
    required this.title,
    required this.description,
    required this.imageUrls,
    required this.location,
    required this.currentLevel,
    required this.status,
    required this.priority,
    required this.assignedTo,
    required this.createdAt,
    required this.updatedAt,
    this.resolvedAt,
    required this.escalationHistory,
  });

  factory ReportModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    final nestedLocation = data?['location'] as Map<String, dynamic>? ?? {};
    return ReportModel(
      reportId: doc.id,
      citizenId: data?['citizenId'] ?? '',
      citizenName: data?['citizenName'] ?? '',
      citizenPhone: data?['citizenPhone'] ?? '',
      category: data?['category'] ?? '',
      title: data?['title'] ?? '',
      description: data?['description'] ?? '',
      imageUrls: List<String>.from(data?['imageUrls'] ?? []),
      location: {
        ...nestedLocation,
        'village': (nestedLocation['village'] ?? data?['village'] ?? '') as String,
        'cell': (nestedLocation['cell'] ?? data?['cell'] ?? '') as String,
        'sector': (nestedLocation['sector'] ?? data?['sector'] ?? '') as String,
        'district': (nestedLocation['district'] ?? data?['district'] ?? '') as String,
      },
      currentLevel: data?['currentLevel'] ?? 'village',
      status: data?['status'] ?? 'pending',
      priority: data?['priority'] ?? 'medium',
      assignedTo: data?['assignedTo'] ?? '',
      createdAt: (data?['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data?['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      resolvedAt: (data?['resolvedAt'] as Timestamp?)?.toDate(),
      escalationHistory: List<Map<String, dynamic>>.from(data?['escalationHistory'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'reportId': reportId,
      'citizenId': citizenId,
      'citizenName': citizenName,
      'citizenPhone': citizenPhone,
      'category': category,
      'title': title,
      'description': description,
      'imageUrls': imageUrls,
      'location': location,
      'currentLevel': currentLevel,
      'status': status,
      'priority': priority,
      'assignedTo': assignedTo,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'resolvedAt': resolvedAt,
      'escalationHistory': escalationHistory,
    };
  }

  Color get statusColor {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'in-progress':
        return Colors.blue;
      case 'escalated':
        return AppColors.error;
      case 'resolved':
        return AppColors.success;
      case 'rejected':
        return Colors.grey;
      default:
        return AppColors.textMuted;
    }
  }

  Color get priorityColor {
    switch (priority) {
      case 'critical':
        return AppColors.critical;
      case 'high':
        return AppColors.error;
      case 'medium':
        return AppColors.warning;
      case 'low':
        return Colors.grey;
      default:
        return AppColors.textMuted;
    }
  }

  String get statusLabel {
    return status.replaceAll('_', ' ').split(' ').map((word) => word[0].toUpperCase() + word.substring(1)).join(' ');
  }

  String get priorityLabel {
    return priority[0].toUpperCase() + priority.substring(1);
  }

  int get escalationIndex => kLevels.indexOf(currentLevel);

  bool get canEscalate => escalationIndex < 3;

  ReportModel copyWith({
    String? reportId,
    String? citizenId,
    String? citizenName,
    String? citizenPhone,
    String? category,
    String? title,
    String? description,
    List<String>? imageUrls,
    Map<String, dynamic>? location,
    String? currentLevel,
    String? status,
    String? priority,
    String? assignedTo,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? resolvedAt,
    List<Map<String, dynamic>>? escalationHistory,
  }) {
    return ReportModel(
      reportId: reportId ?? this.reportId,
      citizenId: citizenId ?? this.citizenId,
      citizenName: citizenName ?? this.citizenName,
      citizenPhone: citizenPhone ?? this.citizenPhone,
      category: category ?? this.category,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrls: imageUrls ?? this.imageUrls,
      location: location ?? this.location,
      currentLevel: currentLevel ?? this.currentLevel,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      assignedTo: assignedTo ?? this.assignedTo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      escalationHistory: escalationHistory ?? this.escalationHistory,
    );
  }
}
