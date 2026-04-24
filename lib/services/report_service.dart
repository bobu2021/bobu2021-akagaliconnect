import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../models/report_model.dart';

class ReportService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  String _normalizeLocation(String? value) {
    return (value ?? '').trim().toLowerCase();
  }

  String _reportLocation(ReportModel report, String key) {
    final value = report.location[key];
    return value is String ? value : '';
  }
  
  Future<String?> submitReport({
    required String citizenId,
    required String citizenName,
    required String citizenPhone,
    required String category,
    required String title,
    required String description,
    required String village,
    required String cell,
    required String sector,
    required String district,
    required String priority,
    List<File>? images,
    GeoPoint? geopoint,
  }) async {
    try {
      List<String> imageUrls = [];

      // Upload images if provided
      if (images != null && images.isNotEmpty) {
        for (int i = 0; i < images.length; i++) {
          final file = images[i];
          final fileName = 'reports/$citizenId/${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
          final ref = _storage.ref().child(fileName);
          await ref.putFile(file);
          final url = await ref.getDownloadURL();
          imageUrls.add(url);
        }
      }

      // Find village leader for auto-assignment
      final villageLeaderQuery = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'village_leader')
          .where('village', isEqualTo: village)
          .limit(1)
          .get();

      String assignedTo = villageLeaderQuery.docs.isNotEmpty ? villageLeaderQuery.docs.first.id : '';

      // Create report document
      final reportDoc = _firestore.collection('reports').doc();
      final reportData = {
        'citizenId': citizenId,
        'citizenName': citizenName,
        'citizenPhone': citizenPhone,
        'category': category,
        'title': title,
        'description': description,
        'imageUrls': imageUrls,
        // Nested location (kept for compatibility)
        'location': {
          'village': village,
          'cell': cell,
          'sector': sector,
          'district': district,
          'geopoint': geopoint,
        },
        // Flat fields for easy querying without composite indexes
        'village': village,
        'cell': cell,
        'sector': sector,
        'district': district,
        'currentLevel': 'village',
        'status': 'pending',
        'priority': priority,
        'assignedTo': assignedTo,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'escalationHistory': [],
      };

      await reportDoc.set(reportData);
      return reportDoc.id;
    } catch (e) {
      debugPrint('Submit report error: $e');
      return null;
    }
  }

  Stream<List<ReportModel>> getCitizenReports(String citizenId) {
    return _firestore
        .collection('reports')
        .where('citizenId', isEqualTo: citizenId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs.map((doc) => ReportModel.fromFirestore(doc)).toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  /// Reports specifically assigned to a leader (by village matching or admin assignment).
  Stream<List<ReportModel>> getAssignedReports(String userId) {
    return _firestore
        .collection('reports')
        .where('assignedTo', isEqualTo: userId)
        .snapshots()
        .map((s) {
          final list = s.docs.map((d) => ReportModel.fromFirestore(d)).toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  Stream<List<ReportModel>> getLeaderReports({
    required String role,
    String? village,
    String? cell,
    String? sector,
    String? district,
  }) {
    // Fetch all reports then filter client-side.
    // This handles both old reports (nested location.* fields only) and new
    // reports (flat top-level fields added alongside the nested map).
    // Using a Firestore where() on flat fields would silently miss old documents
    // that pre-date the flat-field migration.
    return _firestore.collection('reports').snapshots().asyncMap((snapshot) async {
      final all = snapshot.docs
          .map((doc) => ReportModel.fromFirestore(doc))
          .toList();

      List<ReportModel> filtered;
      switch (role) {
        case 'village_leader':
          filtered = (village != null && village.isNotEmpty)
              ? all.where((r) {
                  final v = _reportLocation(r, 'village');
                  return _normalizeLocation(v) ==
                      _normalizeLocation(village);
                }).toList()
              : all;
          break;
        case 'cell_leader':
          if (cell != null && cell.isNotEmpty) {
            final leaderDocs = await _firestore
                .collection('users')
                .where('role', isEqualTo: 'village_leader')
                .where('cell', isEqualTo: cell)
                .get();

            final leaderIds = leaderDocs.docs.map((d) => d.id).toSet();
            final leaderVillages = leaderDocs.docs
                .map((d) => _normalizeLocation(d.data()['village'] as String?))
                .where((v) => v.isNotEmpty)
                .toSet();

            filtered = all.where((r) {
              final reportCell =
                _normalizeLocation(_reportLocation(r, 'cell'));
              final reportVillage =
                  _normalizeLocation(_reportLocation(r, 'village'));
              final byCell = reportCell == _normalizeLocation(cell);
              final assignedToVillageLeader =
                  r.assignedTo.isNotEmpty && leaderIds.contains(r.assignedTo);

              return byCell ||
                assignedToVillageLeader ||
                  leaderVillages.contains(reportVillage);
            }).toList();
          } else {
            filtered = all;
          }
          break;
        case 'sector_exec':
          filtered = (sector != null && sector.isNotEmpty)
              ? all.where((r) {
                  final s = _reportLocation(r, 'sector');
                  return _normalizeLocation(s) ==
                      _normalizeLocation(sector);
                }).toList()
              : all;
          break;
        case 'district_officer':
          filtered = (district != null && district.isNotEmpty)
              ? all.where((r) {
                  final d = _reportLocation(r, 'district');
                  return _normalizeLocation(d) ==
                      _normalizeLocation(district);
                }).toList()
              : all;
          break;
        default:
          // admin — sees all
          filtered = all;
      }

      filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return filtered;
    });
  }

  Stream<Map<String, int>> getCellLeaderTrackingDiagnostics({
    required String cell,
  }) {
    return _firestore.collection('reports').snapshots().asyncMap((snapshot) async {
      final normalizedCell = _normalizeLocation(cell);
      final all = snapshot.docs
          .map((doc) => ReportModel.fromFirestore(doc))
          .toList();

      if (normalizedCell.isEmpty) {
        return {
          'totalReports': all.length,
          'villageLeaderCount': 0,
          'matchedByCell': 0,
          'matchedByAssignedLeader': 0,
          'matchedByVillageInCell': 0,
          'matchedAny': 0,
        };
      }

      final leaderDocs = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'village_leader')
          .where('cell', isEqualTo: cell)
          .get();

      final leaderIds = leaderDocs.docs.map((d) => d.id).toSet();
      final leaderVillages = leaderDocs.docs
          .map((d) => _normalizeLocation(d.data()['village'] as String?))
          .where((v) => v.isNotEmpty)
          .toSet();

      var matchedByCell = 0;
      var matchedByAssignedLeader = 0;
      var matchedByVillageInCell = 0;
      var matchedAny = 0;

      for (final report in all) {
        final reportCell = _normalizeLocation(_reportLocation(report, 'cell'));
        final reportVillage = _normalizeLocation(_reportLocation(report, 'village'));
        final byCell = reportCell == normalizedCell;
        final byAssigned =
            report.assignedTo.isNotEmpty && leaderIds.contains(report.assignedTo);
        final byVillage = leaderVillages.contains(reportVillage);

        if (byCell) matchedByCell++;
        if (byAssigned) matchedByAssignedLeader++;
        if (byVillage) matchedByVillageInCell++;
        if (byCell || byAssigned || byVillage) matchedAny++;
      }

      return {
        'totalReports': all.length,
        'villageLeaderCount': leaderDocs.docs.length,
        'matchedByCell': matchedByCell,
        'matchedByAssignedLeader': matchedByAssignedLeader,
        'matchedByVillageInCell': matchedByVillageInCell,
        'matchedAny': matchedAny,
      };
    });
  }

  Future<void> updateStatus(String reportId, String newStatus) async {
    try {
      final updates = {
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (newStatus == 'resolved') {
        updates['resolvedAt'] = FieldValue.serverTimestamp();
      }

      await _firestore.collection('reports').doc(reportId).update(updates);
    } catch (e) {
      debugPrint('Update status error: $e');
    }
  }

  Future<void> escalateReport({
    required String reportId,
    required String fromLevel,
    required String escalatedBy,
    required String reason,
  }) async {
    try {
      final kLevels = ['village', 'cell', 'sector', 'district'];
      final currentIndex = kLevels.indexOf(fromLevel);
      final nextLevel = kLevels[currentIndex + 1];

      await _firestore.collection('reports').doc(reportId).update({
        'currentLevel': nextLevel,
        'status': 'escalated',
        'updatedAt': FieldValue.serverTimestamp(),
        'escalationHistory': FieldValue.arrayUnion([
          {
            'from': fromLevel,
            'to': nextLevel,
            'by': escalatedBy,
            'reason': reason,
            'date': FieldValue.serverTimestamp(),
          }
        ]),
      });
    } catch (e) {
      debugPrint('Escalate report error: $e');
    }
  }

  Future<void> addResponse({
    required String reportId,
    required String responderId,
    required String responderName,
    required String responderRole,
    required String message,
  }) async {
    try {
      final responseDoc = _firestore.collection('responses').doc();
      await responseDoc.set({
        'reportId': reportId,
        'responderId': responderId,
        'responderName': responderName,
        'responderRole': responderRole,
        'message': message,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Update report status to in-progress
      await _firestore.collection('reports').doc(reportId).update({
        'status': 'in-progress',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Add response error: $e');
    }
  }
}
