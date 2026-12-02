import 'package:equatable/equatable.dart';

/// Directory-wide headline numbers. Every figure is a total returned by the API (the long-service
/// count comes from the backend's `highlighted=true` filter); nothing is computed on the device.
class EmployeeSummary extends Equatable {
  const EmployeeSummary({required this.total, required this.active, required this.inactive, required this.longService});

  final int total;
  final int active;
  final int inactive;
  final int longService;

  @override
  List<Object?> get props => [total, active, inactive, longService];
}
