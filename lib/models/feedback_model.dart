import 'package:cloud_firestore/cloud_firestore.dart';

class FeedbackModel {
  final String feedbackId;
  final String reportId;
  final String citizenId;
  final int rating;
  final bool resolved;
  final String? comment;
  final String? leaderName;
  final DateTime createdAt;

  FeedbackModel({
    required this.feedbackId,
    required this.reportId,
    required this.citizenId,
    required this.rating,
    required this.resolved,
    this.comment,
    this.leaderName,
    required this.createdAt,
  });

  factory FeedbackModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    return FeedbackModel(
      feedbackId: doc.id,
      reportId: data?['reportId'] ?? '',
      citizenId: data?['citizenId'] ?? '',
      rating: data?['rating'] ?? 0,
      resolved: data?['resolved'] ?? false,
      comment: data?['comment'],
      leaderName: data?['leaderName'],
      createdAt: (data?['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'reportId': reportId,
      'citizenId': citizenId,
      'rating': rating,
      'resolved': resolved,
      'comment': comment,
      'leaderName': leaderName,
      'createdAt': createdAt,
    };
  }
}
