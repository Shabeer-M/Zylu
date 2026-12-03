import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_banner.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/department_detail.dart';
import '../bloc/department_form/department_form_cubit.dart';

/// Opens the create/edit dialog. Resolves to the saved department, or null when cancelled.
Future<DepartmentDetail?> showDepartmentFormDialog(BuildContext context, {DepartmentDetail? editing}) => showAppDialog<DepartmentDetail>(
      context: context,
      barrierDismissible: false,
      builder: (context) => BlocProvider(
        create: (_) => sl<DepartmentFormCubit>(param1: editing?.id),
        child: DepartmentFormDialog(editing: editing),
      ),
    );

/// Name and description, with the server's field errors shown on their fields (422).
class DepartmentFormDialog extends StatefulWidget {
  const DepartmentFormDialog({super.key, this.editing});

  final DepartmentDetail? editing;

  @override
  State<DepartmentFormDialog> createState() => _DepartmentFormDialogState();
}

class _DepartmentFormDialogState extends State<DepartmentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.editing?.name);
  late final _description = TextEditingController(text: widget.editing?.description);

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<DepartmentFormCubit>().submit(DepartmentDraft(name: _name.text, description: _description.text));
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<DepartmentFormCubit, DepartmentFormState>(
        listener: (context, state) {
          if (state.status == DepartmentFormStatus.saved) Navigator.of(context).pop(state.saved);
        },
        builder: (context, state) {
          final editing = widget.editing != null;
          final failure = state.failure;
          // Field errors appear on their fields; anything else (network, 401, a 422 for another field) as a banner.
          final showsOnFields = failure is ValidationFailure && (state.fieldError('name') != null || state.fieldError('description') != null);
          final generalError = failure != null && !showsOnFields ? failure.message : null;
          return AppDialog(
            title: editing ? 'Edit department' : 'Add department',
            icon: editing ? Icons.edit_outlined : Icons.apartment_rounded,
            iconColor: AppColors.primary,
            iconBackground: AppColors.primarySoft,
            maxWidth: 480,
            content: Form(
              key: _formKey,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (generalError != null) ...[AppBanner(message: generalError, tone: AppBannerTone.error), const SizedBox(height: AppSpacing.md)],
                AppTextField(
                  key: const Key('field-department-name'),
                  label: 'Name',
                  isRequired: true,
                  controller: _name,
                  autofocus: true,
                  enabled: !state.isSubmitting,
                  textInputAction: TextInputAction.next,
                  errorText: state.fieldError('name'),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.length < 2) return 'Enter at least 2 characters.';
                    if (text.length > 100) return 'Use at most 100 characters.';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('field-department-description'),
                  label: 'Description',
                  controller: _description,
                  enabled: !state.isSubmitting,
                  hint: 'What does this department do? (optional)',
                  errorText: state.fieldError('description'),
                  validator: (value) => (value?.trim().length ?? 0) > 1000 ? 'Use at most 1000 characters.' : null,
                ),
              ]),
            ),
            actions: [
              AppButton(key: const Key('cancel-department'), label: 'Cancel', variant: AppButtonVariant.secondary, onPressed: state.isSubmitting ? null : () => Navigator.of(context).pop()),
              AppButton(key: const Key('save-department'), label: editing ? 'Save changes' : 'Add department', isLoading: state.isSubmitting, onPressed: _submit),
            ],
          );
        },
      );
}
