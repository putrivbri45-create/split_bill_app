import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/routes.dart';
import '../../../../config/theme.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../data/group_repository.dart';
import '../../domain/models/group_model.dart';
import '../bloc/group_bloc.dart';

/// Opens a modal dialog that lets the current user join an existing group via
/// a 6-character invite code (e.g. `A7K9M2`).
Future<GroupModel?> showJoinGroupDialog(BuildContext context) {
  return showDialog<GroupModel>(
    context: context,
    builder: (_) => const _JoinGroupDialog(),
  );
}

class _JoinGroupDialog extends StatefulWidget {
  const _JoinGroupDialog();

  @override
  State<_JoinGroupDialog> createState() => _JoinGroupDialogState();
}

class _JoinGroupDialogState extends State<_JoinGroupDialog> {
  final TextEditingController _codeController = TextEditingController();
  bool _isJoining = false;
  String? _errorText;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length < 4) {
      setState(() => _errorText = 'Masukkan kode undangan grup (minimal 4 karakter).');
      return;
    }

    setState(() {
      _isJoining = true;
      _errorText = null;
    });

    try {
      final authState = context.read<AuthBloc>().state;
      final user = authState is Authenticated ? authState.user : null;
      final member = GroupMemberModel(
        id: '',
        groupId: '',
        userId: user?.id ?? 'user-putri-01',
        role: 'member',
        userName: (user?.fullName.trim().isNotEmpty == true)
            ? user!.fullName.trim()
            : 'Anggota',
        phoneNumber: user?.phoneNumber,
        avatarUrl: user?.avatarUrl,
      );

      final repo = RepositoryProvider.of<GroupRepository>(context);
      final joined = await repo.joinGroupByInviteCode(
        inviteCode: code,
        member: member,
      );

      if (!mounted) return;
      context.read<GroupBloc>().add(WatchGroupsEvent(userId: member.userId));
      Navigator.pop(context, joined);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Berhasil bergabung ke grup "${joined.name}"'),
          backgroundColor: AppColors.primaryContainer,
        ),
      );
      Navigator.pushNamed(context, AppRoutes.groupDetail, arguments: joined);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isJoining = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: palette.mintTint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.qr_code_2_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Gabung Grup',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Masukkan kode undangan dari teman Anda untuk terhubung ke grup yang sama secara realtime.',
            style: AppText.bodySm.copyWith(color: palette.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _codeController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 12,
            enabled: !_isJoining,
            decoration: InputDecoration(
              labelText: 'Kode Undangan',
              hintText: 'Contoh: A7K9M2',
              counterText: '',
              errorText: _errorText,
              prefixIcon: const Icon(Icons.key_rounded),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isJoining ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isJoining ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryContainer,
            foregroundColor: Colors.white,
          ),
          child: _isJoining
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Gabung'),
        ),
      ],
    );
  }
}
