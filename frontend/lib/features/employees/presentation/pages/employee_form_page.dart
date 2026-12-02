import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employee_draft.dart';
import '../../domain/entities/employment_status.dart';
import '../bloc/employee_form/employee_form_bloc.dart';

/// FF-09: create and edit, client validation that mirrors the API, server errors mapped to fields.
/// Pops `true` after a successful save.
class EmployeeFormPage extends StatelessWidget {
  const EmployeeFormPage({super.key});

  @override
  Widget build(BuildContext context) {
    final editing = context.read<EmployeeFormBloc>().isEditing;
    return BlocBuilder<EmployeeFormBloc, EmployeeFormState>(
      buildWhen: (previous, current) => previous.status != current.status && (previous.status == EmployeeFormStatus.loading || current.status == EmployeeFormStatus.loadFailure),
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => context.canPop() ? context.pop(false) : context.go(Routes.employees)),
          title: Text(editing ? 'Edit employee' : 'Add employee'),
        ),
        body: switch (state.status) {
          EmployeeFormStatus.loading => const LoadingView(),
          EmployeeFormStatus.loadFailure =>
            ErrorView(failure: state.failure!, onRetry: () => context.read<EmployeeFormBloc>().add(const EmployeeFormStarted())),
          _ => _EmployeeForm(initial: state.initial),
        },
      ),
    );
  }
}

class _EmployeeForm extends StatefulWidget {
  const _EmployeeForm({required this.initial});

  final Employee? initial;

  @override
  State<_EmployeeForm> createState() => _EmployeeFormState();
}

class _EmployeeFormState extends State<_EmployeeForm> {
  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.initial?.employeeCode);
  late final _firstName = TextEditingController(text: widget.initial?.firstName);
  late final _lastName = TextEditingController(text: widget.initial?.lastName);
  late final _email = TextEditingController(text: widget.initial?.email);
  late final _phone = TextEditingController(text: widget.initial?.phone);
  late final _designation = TextEditingController(text: widget.initial?.designation);
  late int? _departmentId = widget.initial?.department.id;
  late DateTime? _joiningDate = widget.initial?.joiningDate;
  late EmploymentStatus _status = widget.initial?.status ?? EmploymentStatus.active;
  Map<String, List<String>> _serverErrors = const {};
  bool _dateTouched = false;

  @override
  void dispose() {
    for (final c in [_code, _firstName, _lastName, _email, _phone, _designation]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _server(String field) => _serverErrors[field]?.firstOrNull;

  void _clearServer(String field) {
    if (_serverErrors.containsKey(field)) setState(() => _serverErrors = {..._serverErrors}..remove(field));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateDisplay.pickerInitialDate(_joiningDate),
      firstDate: DateTime.utc(1950),
      lastDate: DateDisplay.deviceToday(),
      helpText: 'Joining date',
    );
    if (picked != null) {
      setState(() {
        _joiningDate = DateTime.utc(picked.year, picked.month, picked.day);
        _dateTouched = true;
      });
      _clearServer('joining_date');
    }
  }

  void _submit() {
    setState(() => _dateTouched = true);
    if (!(_formKey.currentState?.validate() ?? false) || _joiningDate == null || _departmentId == null) return;
    context.read<EmployeeFormBloc>().add(EmployeeFormSubmitted(EmployeeDraft(
          employeeCode: _code.text.trim(),
          firstName: _firstName.text.trim(),
          lastName: _lastName.text.trim(),
          email: _email.text.trim().toLowerCase(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          designation: _designation.text.trim(),
          departmentId: _departmentId!,
          joiningDate: _joiningDate!,
          status: _status,
        )));
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<EmployeeFormBloc, EmployeeFormState>(
        listenWhen: (previous, current) => previous.status != current.status || previous.failure != current.failure,
        listener: (context, state) {
          if (state.status == EmployeeFormStatus.success) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${state.saved!.fullName} was saved.')));
            context.canPop() ? context.pop(true) : context.go(Routes.employee(state.saved!.id));
          } else if (state.failure != null) {
            setState(() => _serverErrors = state.fieldErrors);
            _formKey.currentState?.validate();
            if (state.fieldErrors.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.failure!.message)));
            }
          }
        },
        builder: (context, state) {
          final submitting = state.status == EmployeeFormStatus.submitting;
          final departments = context.watch<DepartmentOptionsBloc>().state;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Form(
                  key: _formKey,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (state.failure != null && state.fieldErrors.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text('Please correct the highlighted fields.', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      ),
                    _field(
                      key: 'employee_code',
                      controller: _code,
                      label: 'Employee code',
                      hint: 'e.g. ZYL-0123',
                      enabled: !submitting,
                      capitalization: TextCapitalization.characters,
                      formatters: [_UpperCaseFormatter()],
                      validator: (v) => RegExp(r'^[A-Z0-9-]{3,20}$').hasMatch(v.trim()) ? null : '3–20 characters: A–Z, 0–9 and hyphens',
                    ),
                    _twoColumns(
                      _field(key: 'first_name', controller: _firstName, label: 'First name', enabled: !submitting, validator: (v) => _required(v, 'first name', 100)),
                      _field(key: 'last_name', controller: _lastName, label: 'Last name', enabled: !submitting, validator: (v) => _required(v, 'last name', 100)),
                    ),
                    _field(
                      key: 'email',
                      controller: _email,
                      label: 'Email',
                      enabled: !submitting,
                      keyboard: TextInputType.emailAddress,
                      validator: (v) {
                        final text = v.trim();
                        if (text.isEmpty) return 'Enter the email';
                        if (text.length > 255 || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) return 'Enter a valid email address';
                        return null;
                      },
                    ),
                    _field(
                      key: 'phone',
                      controller: _phone,
                      label: 'Phone (optional)',
                      enabled: !submitting,
                      keyboard: TextInputType.phone,
                      validator: (v) => v.trim().isEmpty || RegExp(r'^\+?[0-9 ()-]{7,20}$').hasMatch(v.trim()) ? null : '7–20 digits; + ( ) - and spaces allowed',
                    ),
                    _field(key: 'designation', controller: _designation, label: 'Designation', enabled: !submitting, validator: (v) => _required(v, 'designation', 100)),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: DropdownButtonFormField<int>(
                        key: ValueKey('field-department_id-${departments.departments.length}'),
                        initialValue: departments.departments.any((d) => d.id == _departmentId) ? _departmentId : null,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: departments.status == DepartmentOptionsStatus.loading ? 'Department (loading…)' : 'Department',
                          errorText: _server('department_id') ??
                              (departments.status == DepartmentOptionsStatus.failure ? 'Departments could not be loaded: ${departments.failure!.message}' : null),
                        ),
                        items: [for (final d in departments.departments) DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis))],
                        onChanged: submitting ? null : (value) => setState(() {
                          _departmentId = value;
                          _clearServer('department_id');
                        }),
                        validator: (value) => value == null ? 'Choose a department' : null,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: InkWell(
                        key: const Key('field-joining_date'),
                        onTap: submitting ? null : _pickDate,
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Joining date',
                            suffixIcon: const Icon(Icons.calendar_month_outlined),
                            errorText: _server('joining_date') ?? (_dateTouched && _joiningDate == null ? 'Choose the joining date' : null),
                          ),
                          child: Text(_joiningDate == null ? 'Select a date' : DateDisplay.long(_joiningDate!)),
                        ),
                      ),
                    ),
                    Text('Status', style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    SegmentedButton<EmploymentStatus>(
                      key: const Key('field-status'),
                      segments: const [
                        ButtonSegment(value: EmploymentStatus.active, label: Text('Active'), icon: Icon(Icons.check_circle_outline)),
                        ButtonSegment(value: EmploymentStatus.inactive, label: Text('Inactive'), icon: Icon(Icons.pause_circle_outline)),
                      ],
                      selected: {_status},
                      onSelectionChanged: submitting ? null : (value) => setState(() => _status = value.first),
                    ),
                    if (_server('status') != null)
                      Padding(padding: const EdgeInsets.only(top: 6), child: Text(_server('status')!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const Key('save-employee'),
                      onPressed: submitting ? null : _submit,
                      icon: submitting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
                      label: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(widget.initial == null ? 'Create employee' : 'Save changes')),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      );

  String? _required(String value, String name, int max) {
    final text = value.trim();
    if (text.isEmpty) return 'Enter the $name';
    if (text.length > max) return 'At most $max characters';
    return null;
  }

  Widget _twoColumns(Widget a, Widget b) => LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 520
            ? Column(children: [a, b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]),
      );

  Widget _field({
    required String key,
    required TextEditingController controller,
    required String label,
    required bool enabled,
    required String? Function(String value) validator,
    String? hint,
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          key: Key('field-$key'),
          controller: controller,
          enabled: enabled,
          keyboardType: keyboard,
          textCapitalization: capitalization,
          inputFormatters: formatters,
          decoration: InputDecoration(labelText: label, hintText: hint),
          forceErrorText: _server(key),
          onChanged: (_) => _clearServer(key),
          validator: (value) => validator(value ?? ''),
        ),
      );
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) => newValue.copyWith(text: newValue.text.toUpperCase());
}
