enum AppRole { owner, admin, editor, viewer }

enum AppPermission {
  create,
  read,
  update,
  delete,
  approve,
  manageUsers,
  accessReports,
  configureSettings,
  exportReports,
}

extension AppRolePermissions on AppRole {
  String get value => name;

  String get label => switch (this) {
        AppRole.owner => 'Owner',
        AppRole.admin => 'Admin',
        AppRole.editor => 'Editor',
        AppRole.viewer => 'Viewer',
      };

  bool allows(AppPermission permission) => switch (this) {
        AppRole.owner => true,
        AppRole.admin => permission != AppPermission.exportReports,
        AppRole.editor => switch (permission) {
            AppPermission.create ||
            AppPermission.read ||
            AppPermission.update ||
            AppPermission.accessReports =>
              true,
            _ => false,
          },
        AppRole.viewer => permission == AppPermission.read,
      };
}

class AppAuthorization {
  const AppAuthorization({
    required this.uid,
    required this.role,
    required this.staffId,
    required this.enabled,
  });

  final String uid;
  final AppRole role;
  final int? staffId;
  final bool enabled;

  factory AppAuthorization.fromMap(String uid, Map<String, dynamic> data) {
    if (data['enabled'] != true) {
      throw AuthorizationProfileException(
        'គណនីនេះមិនទាន់ត្រូវបានអនុញ្ញាតទេ។ សូមកំណត់ '
        'authorized_users/$uid.enabled = true នៅក្នុង Firestore។',
      );
    }

    final roleName = data['role'];
    final role = AppRole.values.where((item) => item.value == roleName);
    final staffId = data['staffId'];
    if (role.isEmpty) {
      throw AuthorizationProfileException(
        'គណនីនេះមិនទាន់មាន Role ត្រឹមត្រូវទេ។ នៅក្នុង Firestore សូមកំណត់ '
        'authorized_users/$uid.role ជា owner, admin, editor ឬ viewer '
        '(អក្សរតូច)។ កំណត់ owner តែសម្រាប់គណនី Owner ប៉ុណ្ណោះ។',
      );
    }
    final parsedRole = role.first;
    if (parsedRole == AppRole.viewer && (staffId is! int || staffId <= 0)) {
      throw AuthorizationProfileException(
        'គណនី Viewer ត្រូវភ្ជាប់ទៅកំណត់ត្រាព្រះសង្ឃមួយ។ សូមកំណត់ '
        'authorized_users/$uid.staffId ជា ID ចំនួនគត់វិជ្ជមាន '
        'របស់ព្រះសង្ឃក្នុង collection staff។',
      );
    }
    if (parsedRole != AppRole.viewer && staffId != null) {
      throw AuthorizationProfileException(
        'គណនី ${parsedRole.label} មិនត្រូវមាន staffId ទេ។ សូមលុប field '
        'authorized_users/$uid.staffId ចេញ ឬកំណត់វាជា null។',
      );
    }

    return AppAuthorization(
      uid: uid,
      role: parsedRole,
      staffId: staffId as int?,
      enabled: true,
    );
  }
}

class AuthorizationProfileException implements Exception {
  const AuthorizationProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}
