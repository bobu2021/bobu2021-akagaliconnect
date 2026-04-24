const List<String> kTaskTypes = [
  'Community Cleanup',
  'Road Repair Inspection',
  'Water Supply Check',
  'Security Patrol',
  'Health Awareness Campaign',
  'Education Support Visit',
  'Agriculture Assistance',
  'Citizen Registration Drive',
  'Report Investigation',
  'Infrastructure Assessment',
  'Meeting Organization',
  'Sanitation Inspection',
  'Other',
];

const List<String> kCategories = [
  'Road Damage / Infrastructure',
  'Water Supply',
  'Security Concerns',
  'Health Services',
  'Education',
  'Environment / Sanitation',
  'Agriculture',
  'General Requests',
  'Other',
];

const List<String> kDistricts = [
  'Bugesera',
  'Bugesera City',
  'Bugesera Rural',
  'Bugesera Suburban',
  'Bududa',
  'Bugiri',
  'Buhweju',
  'Buikwe',
  'Bukedea',
  'Bukomansimbi',
  'Bukwo',
  'Bulambuli',
  'Bulisa',
  'Bundibugyo',
  'Bushenyi',
  'Bushenyi-Ishaka',
  'Busia',
  'Butaleja',
  'Butambala',
  'Butikamu',
  'Butuntu',
  'Buwalasi',
  'Buwekula',
  'Buyende',
  'Buyijja',
  'Buyima',
  'Buyinge',
  'Buyinja',
  'Buyira',
  'Buyondo',
];

const Map<String, String> kRoles = {
  'citizen': 'Citizen',
  'village_leader': 'Village Leader',
  'cell_leader': 'Cell Leader',
  'sector_exec': 'Sector Executive',
  'district_officer': 'District Officer',
  'admin': 'Administrator',
};

const List<String> kLevels = ['village', 'cell', 'sector', 'district'];

const List<String> kStatuses = ['pending', 'in-progress', 'escalated', 'resolved', 'rejected'];

const List<String> kPriorities = ['low', 'medium', 'high', 'critical'];

final RegExp kPhoneRegex = RegExp(r'^(\+?250|0)7[2-9]\d{7}$');
