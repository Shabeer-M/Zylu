import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_banner.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dropdown.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/responsive_content.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../../departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employee_draft.dart';
import '../../domain/entities/employment_status.dart';
import '../bloc/employee_form/employee_form_bloc.dart';

/// FF-09: create and edit with client validation that mirrors the API, and server errors shown on
/// their fields. Pops `true` after a successful save.
class EmployeeFormPage extends StatelessWidget {
  const EmployeeFormPage({super.key});

  void _cancel(BuildContext context) {
    if (context.canPop()) {
      context.pop(false);
    } else {
      context.go(Routes.employees);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = context.read<EmployeeFormBloc>().isEditing;
    return BlocBuilder<EmployeeFormBloc, EmployeeFormState>(
      buildWhen: (previous, current) => previous.status != current.status && (previous.status == EmployeeFormStatus.loading || current.status == EmployeeFormStatus.loadFailure),
      builder: (context, state) => ResponsiveScaffold(
        title: editing ? 'Edit employee' : 'Add employee',
        showBack: true,
        onBack: () => _cancel(context),
        body: switch (state.status) {
          EmployeeFormStatus.loading => const _FormSkeleton(),
          EmployeeFormStatus.loadFailure => AppErrorState(failure: state.failure!, onRetry: () => context.read<EmployeeFormBloc>().add(const EmployeeFormStarted())),
          _ => SingleChildScrollView(child: ResponsiveContent(maxWidth: AppSpacing.formMaxWidth, child: _EmployeeForm(initial: state.initial, onCancel: () => _cancel(context)))),
        },
      ),
    );
  }
}

class _EmployeeForm extends StatefulWidget {
  const _EmployeeForm({required this.initial, required this.onCancel});

  final Employee? initial;
  final VoidCallback onCancel;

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

  bool get _editing => widget.initial != null;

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

  String? _required(String value, String name, int max) {
    final text = value.trim();
    if (text.isEmpty) return 'Enter the $name';
    if (text.length > max) return 'At most $max characters';
    return null;
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<EmployeeFormBloc, EmployeeFormState>(
        listenWhen: (previous, current) => previous.status != current.status || previous.failure != current.failure,
        listener: (context, state) {
          if (state.status == EmployeeFormStatus.success) {
            AppSnackbar.show(context, '${state.saved!.fullName} was saved.', tone: AppSnackTone.success);
            context.canPop() ? context.pop(true) : context.go(Routes.employee(state.saved!.id));
          } else if (state.failure != null) {
            setState(() => _serverErrors = state.fieldErrors);
            _formKey.currentState?.validate();
            if (state.fieldErrors.isEmpty) AppSnackbar.show(context, state.failure!.message, tone: AppSnackTone.error);
          }
        },
        builder: (context, state) {
          final submitting = state.status == EmployeeFormStatus.submitting;
          final departments = context.watch<DepartmentOptionsBloc>().state;
          final name = widget.initial?.fullName;

          return Form(
            key: _formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppSectionHeader(
                large: true,
                title: _editing ? 'Edit employee' : 'Add employee',
                description: _editing ? 'Update ${name ?? 'this employee'}’s details.' : 'Create a new employee record.',
              ),
              if (state.failure != null && state.fieldErrors.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                const AppBanner(tone: AppBannerTone.error, message: 'Please correct the highlighted fields.'),
              ],
              const SizedBox(height: AppSpacing.xl),
              _Section(
                title: 'Personal information',
                icon: Icons.person_outline_rounded,
                children: [
                  _Columns([
                    AppTextField(key: const Key('field-first_name'), label: 'First name', isRequired: true, controller: _firstName, enabled: !submitting, errorText: _server('first_name'), textInputAction: TextInputAction.next, onChanged: (_) => _clearServer('first_name'), validator: (v) => _required(v ?? '', 'first name', 100)),
                    AppTextField(key: const Key('field-last_name'), label: 'Last name', isRequired: true, controller: _lastName, enabled: !submitting, errorText: _server('last_name'), textInputAction: TextInputAction.next, onChanged: (_) => _clearServer('last_name'), validator: (v) => _required(v ?? '', 'last name', 100)),
                  ]),
                  AppTextField(
                    key: const Key('field-email'),
                    label: 'Email',
                    hint: 'name@company.com',
                    isRequired: true,
                    controller: _email,
                    enabled: !submitting,
                    errorText: _server('email'),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _clearServer('email'),
                    validator: (v) {
                      final text = (v ?? '').trim();
                      if (text.isEmpty) return 'Enter the email';
                      if (text.length > 255 || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) return 'Enter a valid email address';
                      return null;
                    },
                  ),
                  AppTextField(
                    key: const Key('field-phone'),
                    label: 'Phone',
                    hint: '+91 98450 12345',
                    controller: _phone,
                    enabled: !submitting,
                    errorText: _server('phone'),
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _clearServer('phone'),
                    validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^\+?[0-9 ()-]{7,20}$').hasMatch(v!.trim()) ? null : '7–20 digits; + ( ) - and spaces allowed',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _Section(
                title: 'Employment',
                icon: Icons.work_outline_rounded,
                children: [
                  _Columns([
                    AppTextField(
                      key: const Key('field-employee_code'),
                      label: 'Employee code',
                      hint: 'e.g. ZYL-0123',
                      isRequired: true,
                      controller: _code,
                      enabled: !submitting,
                      errorText: _server('employee_code'),
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [_UpperCaseFormatter()],
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _clearServer('employee_code'),
                      validator: (v) => RegExp(r'^[A-Z0-9-]{3,20}$').hasMatch((v ?? '').trim()) ? null : '3–20 characters: A–Z, 0–9 and hyphens',
                    ),
                    AppTextField(key: const Key('field-designation'), label: 'Designation', isRequired: true, controller: _designation, enabled: !submitting, errorText: _server('designation'), textInputAction: TextInputAction.next, onChanged: (_) => _clearServer('designation'), validator: (v) => _required(v ?? '', 'designation', 100)),
                  ]),
                  _Columns([
                    AppDropdown<int>(
                      key: ValueKey('field-department_id-${departments.departments.length}'),
                      label: departments.status == DepartmentOptionsStatus.loading ? 'Department (loading…)' : 'Department',
                      isRequired: true,
                      value: departments.departments.any((d) => d.id == _departmentId) ? _departmentId : null,
                      hint: 'Select a department',
                      errorText: _server('department_id') ?? (departments.status == DepartmentOptionsStatus.failure ? 'Departments could not be loaded: ${departments.failure!.message}' : null),
                      items: [for (final d in departments.departments) DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis))],
                      onChanged: submitting
                          ? null
                          : (value) => setState(() {
                                _departmentId = value;
                                _clearServer('department_id');
                              }),
                      validator: (value) => value == null ? 'Choose a department' : null,
                    ),
                    _DateField(
                      key: const Key('field-joining_date'),
                      value: _joiningDate,
                      errorText: _server('joining_date') ?? (_dateTouched && _joiningDate == null ? 'Choose the joining date' : null),
                      onTap: submitting ? null : _pickDate,
                    ),
                  ]),
                  _StatusField(value: _status, errorText: _server('status'), onChanged: submitting ? null : (value) => setState(() => _status = value)),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              LayoutBuilder(builder: (context, constraints) {
                final cancel = AppButton(key: const Key('cancel-employee'), label: 'Cancel', variant: AppButtonVariant.secondary, expand: constraints.maxWidth < 560, onPressed: submitting ? null : widget.onCancel);
                final save = AppButton(
                  key: const Key('save-employee'),
                  label: _editing ? 'Save changes' : 'Create employee',
                  icon: Icons.check_rounded,
                  isLoading: submitting,
                  expand: constraints.maxWidth < 560,
                  onPressed: submitting ? null : _submit,
                );
                return constraints.maxWidth < 560
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [save, const SizedBox(height: AppSpacing.md), cancel])
                    : Row(mainAxisAlignment: MainAxisAlignment.end, children: [cancel, const SizedBox(width: AppSpacing.md), save]);
              }),
              const SizedBox(height: AppSpacing.xl),
            ]),
          );
        },
      );
}

/// A titled group of fields in a card, with consistent spacing between them.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.icon, required this.children});

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(child: Semantics(header: true, child: Text(title, style: AppTypography.sectionTitle, maxLines: 2, overflow: TextOverflow.ellipsis))),
          ]),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: AppSpacing.lg), children[i]],
        ]),
      );
}

/// Two fields side by side when there is room, stacked otherwise.
class _Columns extends StatelessWidget {
  const _Columns(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: AppSpacing.lg), children[i]]]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: AppSpacing.lg), Expanded(child: children[i])]]);
        },
      );
}

class _DateField extends StatelessWidget {
  const _DateField({super.key, required this.value, required this.errorText, required this.onTap});

  final DateTime? value;
  final String? errorText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const FieldLabel(label: 'Joining date', isRequired: true),
        const SizedBox(height: AppSpacing.sm - 2),
        Semantics(
          button: true,
          label: value == null ? 'Joining date, not selected' : 'Joining date, ${DateDisplay.long(value!)}',
          excludeSemantics: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadius.mdAll,
            child: InputDecorator(
              isEmpty: value == null,
              decoration: InputDecoration(hintText: 'Select a date', errorText: errorText, suffixIcon: const Icon(Icons.calendar_month_outlined, size: 20), fillColor: onTap == null ? AppColors.surfaceMuted : AppColors.surface),
              child: Text(value == null ? '' : DateDisplay.long(value!), style: AppTypography.bodyLarge),
            ),
          ),
        ),
      ]);
}

class _StatusField extends StatelessWidget {
  const _StatusField({required this.value, required this.errorText, required this.onChanged});

  final EmploymentStatus value;
  final String? errorText;
  final ValueChanged<EmploymentStatus>? onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const FieldLabel(label: 'Status', isRequired: true),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<EmploymentStatus>(
            key: const Key('field-status'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: EmploymentStatus.active, label: Text('Active'), icon: Icon(Icons.check_circle_outline_rounded, size: 18)),
              ButtonSegment(value: EmploymentStatus.inactive, label: Text('Inactive'), icon: Icon(Icons.pause_circle_outline_rounded, size: 18)),
            ],
            selected: {value},
            onSelectionChanged: onChanged == null ? null : (selection) => onChanged!(selection.first),
          ),
        ),
        if (errorText != null) Padding(padding: const EdgeInsets.only(top: AppSpacing.sm), child: Text(errorText!, style: AppTypography.caption.copyWith(color: AppColors.errorText))),
      ]);
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) => newValue.copyWith(text: newValue.text.toUpperCase());
}

class _FormSkeleton extends StatelessWidget {
  const _FormSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: 'Loading form',
        child: SingleChildScrollView(
          child: ResponsiveContent(
            maxWidth: AppSpacing.formMaxWidth,
            child: AppShimmerScope(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const AppSkeleton(width: 220, height: 26),
                const SizedBox(height: AppSpacing.xl),
                for (var i = 0; i < 2; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.lgAll, border: Border.all(color: AppColors.border)),
                    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      AppSkeleton(width: 140, height: 16),
                      SizedBox(height: AppSpacing.xl),
                      AppSkeleton(height: 44, radius: AppRadius.md),
                      SizedBox(height: AppSpacing.lg),
                      AppSkeleton(height: 44, radius: AppRadius.md),
                    ]),
                  ),
              ]),
            ),
          ),
        ),
      );
}
