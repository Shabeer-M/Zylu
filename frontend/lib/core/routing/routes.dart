/// URL paths (FF-15: every route is deep-linkable and survives a browser refresh).
abstract final class Routes {
  static const login = '/login';

  /// Where a signed-in administrator lands.
  static const home = dashboard;
  static const dashboard = '/dashboard';
  static const employees = '/employees';
  static const newEmployee = '/employees/new';
  static String employee(int id) => '/employees/$id';
  static String editEmployee(int id) => '/employees/$id/edit';
  static const departments = '/departments';
  static const apiDocs = '/api-docs';
  static const profile = '/profile';
}
