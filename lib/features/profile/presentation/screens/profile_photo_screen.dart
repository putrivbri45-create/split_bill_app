import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../config/theme.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

class ProfilePhotoScreen extends StatefulWidget {
  const ProfilePhotoScreen({super.key});

  @override
  State<ProfilePhotoScreen> createState() => _ProfilePhotoScreenState();
}

class _ProfilePhotoScreenState extends State<ProfilePhotoScreen> {
  final ImagePicker _picker = ImagePicker();
  String? _previewAvatar;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      _previewAvatar = authState.user.avatarUrl;
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final ext = picked.name.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
      final dataUri = 'data:image/$ext;base64,${base64Encode(bytes)}';

      if (!mounted) return;
      setState(() {
        _previewAvatar = dataUri;
        _isSaving = true;
      });

      final authState = context.read<AuthBloc>().state;
      final user = authState is Authenticated ? authState.user : null;

      context.read<AuthBloc>().add(
            AuthUpdateProfileRequested(
              fullName: user?.fullName ?? 'putrivbri',
              phone: user?.phoneNumber ?? '081234567890',
              email: user?.email ?? 'putrivbri@splitbill.id',
              avatarUrl: dataUri,
            ),
          );

      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto profil berhasil diperbarui dari album!'),
            backgroundColor: AppColors.primaryContainer,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? 'Kamera tidak tersedia di perangkat ini, coba pilih dari Album.'
                  : 'Gagal memilih foto: $e',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Profil',
          style: AppText.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.onSurface,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: BlocBuilder<AuthBloc, AuthState>(
          builder: (context, state) {
            final user = state is Authenticated ? state.user : null;
            final fullName = user?.fullName ?? 'Putri Febri';
            final phone = user?.phoneNumber ?? '0812 3456 7890';
            final avatar = _previewAvatar ?? user?.avatarUrl;

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: palette.mintTint,
                            shape: BoxShape.circle,
                          ),
                          child: AppAvatar(
                            imageSource: avatar,
                            fallbackName: fullName,
                            size: 132,
                            borderWidth: 3,
                            borderColor: palette.card,
                          ),
                        ),
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: () => _pickImage(ImageSource.gallery),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(color: palette.background, width: 3),
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    fullName,
                    style: AppText.headlineMd.copyWith(
                      fontWeight: FontWeight.w800,
                      color: palette.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    phone,
                    style: AppText.bodyMedium.copyWith(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 36),
                  CustomButton(
                    text: 'Ganti Foto',
                    icon: Icons.camera_alt_outlined,
                    isLoading: _isSaving,
                    onPressed: () => _pickImage(ImageSource.camera),
                  ),
                  const SizedBox(height: 12),
                  CustomButton(
                    text: 'Album',
                    icon: Icons.photo_library_outlined,
                    variant: ButtonVariant.outline,
                    onPressed: () => _pickImage(ImageSource.gallery),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

