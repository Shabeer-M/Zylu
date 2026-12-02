enum EmploymentStatus {
  active('active', 'Active'),
  inactive('inactive', 'Inactive');

  const EmploymentStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static EmploymentStatus fromApi(String value) => values.firstWhere((s) => s.apiValue == value);
}
