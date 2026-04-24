import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String fullName;
  final String phone;
  final String nationalId;
  final String role;
  final String? village;
  final String? cell;
  final String? sector;
  final String? district;
  final bool isActive;
  final DateTime createdAt;
  final String? fcmToken;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.phone,
    required this.nationalId,
    required this.role,
    this.village,
    this.cell,
    this.sector,
    this.district,
    this.isActive = true,
    required this.createdAt,
    this.fcmToken,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    return UserModel(
      uid: doc.id,
      fullName: data?['fullName'] ?? '',
      phone: data?['phone'] ?? '',
      nationalId: data?['nationalId'] ?? '',
      role: data?['role'] ?? 'citizen',
      village: data?['village'],
      cell: data?['cell'],
      sector: data?['sector'],
      district: data?['district'],
      isActive: data?['isActive'] ?? true,
      createdAt: (data?['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      fcmToken: data?['fcmToken'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'phone': phone,
      'nationalId': nationalId,
      'role': role,
      'village': village,
      'cell': cell,
      'sector': sector,
      'district': district,
      'isActive': isActive,
      'createdAt': createdAt,
      'fcmToken': fcmToken,
    };
  }

  /// Administrative Hierarchy of Rwanda:
  /// Admin (Monitor Only) → Cell Leader (Register Village Leaders) → Village Leader (Register Citizens) → Citizens
  
  bool get isLeader => ['village_leader', 'cell_leader'].contains(role);

  bool get isAdmin => role == 'admin';
  
  bool get isCellLeader => role == 'cell_leader';
  
  bool get isVillageLeader => role == 'village_leader';
  
  bool get isCitizen => role == 'citizen';

  /// Can this user register citizens?
  bool canRegisterCitizen() {
    return isVillageLeader || isCellLeader;
  }

  /// Can this user register village leaders?
  bool canRegisterVillageLeader() {
    return isCellLeader;
  }

  String get displayRole {
    final roleMap = {
      'admin': 'Admin',
      'cell_leader': 'Cell Leader',
      'village_leader': 'Village Leader',
      'citizen': 'Citizen',
    };
    return roleMap[role] ?? role.replaceAll('_', ' ');
  }

  String get initials {
    if (fullName.isEmpty || fullName.trim().isEmpty) {
      return 'U';
    }
    final names = fullName.trim().split(' ');
    if (names.length >= 2) {
      return (names[0][0] + names[1][0]).toUpperCase();
    } else if (names.isNotEmpty && names[0].isNotEmpty) {
      return names[0][0].toUpperCase();
    }
    return 'U';
  }
}
