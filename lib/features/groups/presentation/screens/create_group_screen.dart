import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/theme.dart';
import '../../../../core/algorithm/split_calculator.dart';
import '../../../../core/firebase/firebase_service.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../bloc/group_bloc.dart';
import '../../domain/models/contact_model.dart';
import '../../domain/models/group_model.dart';
import 'select_contacts_screen.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  String _selectedCategory = 'Makanan';
  String _iconName = 'restaurant';
  double _totalAmount = 0.0;
  SplitMethod _splitMethod = SplitMethod.equal;
  String? _payerId;
  bool _isSubmitting = false;
  int _manualMemberSeq = 0;

  final Set<String> _participatingIds = {};
  final Map<String, TextEditingController> _customShareControllers = {};

  final List<Map<String, dynamic>> _categories = [
    {'name': 'Makanan', 'icon': Icons.restaurant_rounded, 'id': 'restaurant'},
    {'name': 'Liburan', 'icon': Icons.flight_takeoff_rounded, 'id': 'flight'},
    {'name': 'Rumah/Kost', 'icon': Icons.home_rounded, 'id': 'home'},
    {'name': 'Acara', 'icon': Icons.celebration_rounded, 'id': 'event'},
    {'name': 'Belanja', 'icon': Icons.shopping_bag_outlined, 'id': 'shopping'},
  ];

  late List<GroupMemberModel> _members;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is Authenticated ? authState.user : null;
    final creatorName = (currentUser?.fullName.trim().isNotEmpty == true)
        ? currentUser!.fullName.trim()
        : 'Putri Buana';
    final creatorPhone = (currentUser?.phoneNumber?.trim().isNotEmpty == true)
        ? currentUser!.phoneNumber!.trim()
        : '0812-3456-7890';

    _members = [
      GroupMemberModel(
        id: 'mem-user',
        groupId: '',
        userId: currentUser?.id ?? 'user-putri-01',
        role: 'admin',
        userName: creatorName,
        phoneNumber: creatorPhone,
        avatarUrl: currentUser?.avatarUrl,
      ),
      if (!FirebaseService.instance.isFirebaseActive) ...const [
        GroupMemberModel(
          id: 'mem-ani',
          groupId: '',
          userId: 'user-ani-02',
          role: 'member',
          userName: 'Ani',
          phoneNumber: '0812-9988-7766',
        ),
        GroupMemberModel(
          id: 'mem-budi',
          groupId: '',
          userId: 'user-budi-03',
          role: 'member',
          userName: 'Budi',
          phoneNumber: '0813-1122-3344',
        ),
        GroupMemberModel(
          id: 'mem-citra',
          groupId: '',
          userId: 'user-citra-04',
          role: 'member',
          userName: 'Citra',
          phoneNumber: '0815-5566-7788',
        ),
      ],
    ];

    _payerId = _members.first.userId;
    for (final m in _members) {
      _participatingIds.add(m.userId);
      _customShareControllers[m.userId] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _amountController.dispose();
    for (final ctrl in _customShareControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _registerMember(GroupMemberModel member) {
    _members.add(member);
    _participatingIds.add(member.userId);
    _customShareControllers.putIfAbsent(
      member.userId,
      () => TextEditingController(),
    );
  }

  void _removeMemberAt(int idx) {
    final removed = _members.removeAt(idx);
    _participatingIds.remove(removed.userId);
    _customShareControllers.remove(removed.userId)?.dispose();
    if (_payerId == removed.userId && _members.isNotEmpty) {
      _payerId = _members.first.userId;
    }
  }

  void _addQuickAmount(double add) {
    setState(() {
      _totalAmount += add;
      _amountController.text = _totalAmount.round().toString();
    });
  }

  void _resetAmount() {
    setState(() {
      _totalAmount = 0.0;
      _amountController.clear();
      for (final ctrl in _customShareControllers.values) {
        ctrl.clear();
      }
    });
  }

  double _getCustomShare(String userId) {
    final ctrl = _customShareControllers[userId];
    if (ctrl == null || ctrl.text.trim().isEmpty) return 0.0;
    return CurrencyFormatter.parse(ctrl.text);
  }

  double get _customSharesTotal {
    double sum = 0.0;
    for (final id in _participatingIds) {
      sum += _getCustomShare(id);
    }
    return sum;
  }

  Map<String, double> _computeEqualShares() {
    final ids = _members
        .where((m) => _participatingIds.contains(m.userId))
        .map((m) => m.userId)
        .toList();
    if (ids.isEmpty || _totalAmount <= 0) return {};
    final res = SplitCalculator.calculate(
      method: SplitMethod.equal,
      participantIds: ids,
      subtotal: _totalAmount,
    );
    return res.isValid ? res.shares : {};
  }

  void _applyEqualToCustomInputs() {
    if (_totalAmount <= 0 || _participatingIds.isEmpty) return;
    final shares = _computeEqualShares();
    setState(() {
      for (final m in _members) {
        final share = shares[m.userId] ?? 0.0;
        _customShareControllers[m.userId]?.text =
            share > 0 ? share.round().toString() : '';
      }
    });
  }

  Future<void> _showInviteRegisteredUserDialog() async {
    final queryCtrl = TextEditingController();
    String? errorMsg;
    bool searching = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Undang Akun Terdaftar'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Cari teman yang sudah mendaftar di aplikasi menggunakan email atau nomor HP mereka.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: queryCtrl,
                    decoration: InputDecoration(
                      labelText: 'Email atau No. HP',
                      hintText: 'teman@email.com / 0812...',
                      errorText: errorMsg,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: searching ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: searching
                      ? null
                      : () async {
                          final q = queryCtrl.text.trim();
                          if (q.isEmpty) {
                            setDialogState(() => errorMsg = 'Masukkan email atau nomor HP');
                            return;
                          }
                          setDialogState(() {
                            searching = true;
                            errorMsg = null;
                          });
                          try {
                            final authRepo =
                                RepositoryProvider.of<AuthRepository>(context);
                            final found = await authRepo.findUserByIdentifier(q);
                            if (found == null) {
                              setDialogState(() {
                                searching = false;
                                errorMsg = 'Akun "$q" tidak ditemukan. Anda juga dapat membagikan kode undangan setelah grup dibuat.';
                              });
                              return;
                            }
                            if (_members.any((m) => m.userId == found.id)) {
                              setDialogState(() {
                                searching = false;
                                errorMsg = '${found.fullName} sudah ada di dalam daftar anggota.';
                              });
                              return;
                            }
                            if (!mounted) return;
                            setState(() {
                              _registerMember(GroupMemberModel(
                                id: 'mem-${found.id}',
                                groupId: '',
                                userId: found.id,
                                userName: found.fullName,
                                phoneNumber: found.phoneNumber,
                                avatarUrl: found.avatarUrl,
                              ));
                            });
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            setDialogState(() {
                              searching = false;
                              errorMsg = 'Gagal mencari akun: $e';
                            });
                          }
                        },
                  child: searching
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Undang'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAddManualMemberDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Tambah Anggota Baru'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  hintText: 'Contoh: Dian',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor WhatsApp (Opsional)',
                  hintText: '0812-xxxx-xxxx',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().isNotEmpty) {
                  final stamp =
                      '${DateTime.now().microsecondsSinceEpoch}-${_manualMemberSeq++}';
                  setState(() {
                    _registerMember(GroupMemberModel(
                      id: 'mem-$stamp',
                      groupId: '',
                      userId: 'user-$stamp',
                      userName: nameCtrl.text.trim(),
                      phoneNumber: phoneCtrl.text.trim().isNotEmpty
                          ? phoneCtrl.text.trim()
                          : null,
                    ));
                  });
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Tambah'),
            ),
          ],
        );
      },
    );
  }

  void _createGroup() {
    if (_isSubmitting) return;
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan masukkan nama grup')),
      );
      return;
    }

    double effectiveTotal = _totalAmount;
    final participatingIds = _members
        .where((m) => _participatingIds.contains(m.userId))
        .map((m) => m.userId)
        .toList();

    Map<String, double>? memberShares;

    if (_splitMethod == SplitMethod.exact && _customSharesTotal > 0 && effectiveTotal <= 0) {
      effectiveTotal = _customSharesTotal;
      _totalAmount = effectiveTotal;
      _amountController.text = effectiveTotal.round().toString();
    }

    if (effectiveTotal > 0) {
      if (participatingIds.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pilih minimal 1 anggota yang ikut pembagian patungan'),
          ),
        );
        return;
      }

      if (_splitMethod == SplitMethod.exact) {
        final exactMap = <String, double>{
          for (final id in participatingIds) id: _getCustomShare(id),
        };
        final result = SplitCalculator.calculate(
          method: SplitMethod.exact,
          participantIds: participatingIds,
          subtotal: effectiveTotal,
          exactAmounts: exactMap,
        );
        if (!result.isValid) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.error ??
                    'Total pembagian per orang harus sama dengan nominal patungan',
              ),
            ),
          );
          return;
        }
        memberShares = result.shares;
      } else {
        final result = SplitCalculator.calculate(
          method: SplitMethod.equal,
          participantIds: participatingIds,
          subtotal: effectiveTotal,
        );
        if (!result.isValid) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.error ?? 'Perhitungan pembagian patungan belum valid'),
            ),
          );
          return;
        }
        memberShares = result.shares;
      }
    }

    final authState = context.read<AuthBloc>().state;
    final currentUserId =
        authState is Authenticated ? authState.user.id : 'user-putri-01';

    final payer = _members.firstWhere(
      (m) => m.userId == _payerId,
      orElse: () => _members.first,
    );

    setState(() => _isSubmitting = true);
    context.read<GroupBloc>().add(CreateGroupEvent(
          name: _nameController.text.trim(),
          category: _selectedCategory,
          iconName: _iconName,
          createdBy: currentUserId,
          description: _descController.text.trim().isNotEmpty
              ? _descController.text.trim()
              : null,
          members: _members,
          initialAmount: effectiveTotal > 0 ? effectiveTotal : null,
          payerId: effectiveTotal > 0 ? payer.userId : null,
          payerName: effectiveTotal > 0 ? payer.userName : null,
          splitType: _splitMethod.code,
          memberShares: memberShares,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDark;
    final equalShares = _computeEqualShares();
    final customTotal = _customSharesTotal;
    final hasCustomOrTotal = _totalAmount > 0 || customTotal > 0;
    final targetTotal = _totalAmount > 0 ? _totalAmount : customTotal;
    final customDiff = targetTotal - customTotal;

    return BlocListener<GroupBloc, GroupState>(
      listener: (context, state) {
        if (!_isSubmitting) return;
        if (state is GroupLoaded) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Grup "${_nameController.text.trim()}" berhasil dibuat'),
            ),
          );
          Navigator.pop(context);
        } else if (state is GroupError) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(
          'Buat Grup Baru',
          style: AppText.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.onSurface,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Buat grup sekaligus atur nominal patungan & pembagian masing-masing anggota.',
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon selector bubble
              Center(
                child: Column(
                  children: [
                    Stack(
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceContainerLow
                                : const Color(0xFFE8FAF3),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.primaryContainer.withValues(alpha: 0.3),
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            _categories.firstWhere(
                                (c) => c['name'] == _selectedCategory)['icon'] as IconData,
                            size: 40,
                            color: AppColors.primaryContainer,
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt_rounded,
                                size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pilih Ikon atau Foto Grup',
                      style: AppText.bodySm.copyWith(color: palette.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Group inputs card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.cardBorder),
                  boxShadow: AppShadows.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nama Grup *',
                      style: AppText.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600, color: palette.onSurface),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Makan Malam Reuni',
                        suffixIcon: _nameController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.cancel_rounded, size: 18),
                                onPressed: () =>
                                    setState(() => _nameController.clear()),
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Deskripsi (Opsional)',
                      style: AppText.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600, color: palette.onSurface),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _descController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Tuliskan catatan atau tujuan grup ini...',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Kategori',
                      style: AppText.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600, color: palette.onSurface),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _categories.map((cat) {
                        final isSelected = _selectedCategory == cat['name'];
                        return GestureDetector(
                          onTap: () => setState(() {
                            _selectedCategory = cat['name'] as String;
                            _iconName = cat['id'] as String;
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primaryContainer
                                  : (isDark
                                      ? AppColors.darkSurfaceContainerLow
                                      : AppColors.surfaceContainerLow),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.transparent
                                    : palette.cardBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  cat['icon'] as IconData,
                                  size: 16,
                                  color: isSelected
                                      ? Colors.white
                                      : palette.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  cat['name'] as String,
                                  style: AppText.labelSm.copyWith(
                                    color: isSelected
                                        ? Colors.white
                                        : palette.onSurfaceVariant,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Nominal Patungan & Metode Pembagian Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.cardBorder),
                  boxShadow: AppShadows.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Nominal Patungan',
                          style: AppText.headlineSm.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: palette.onSurface,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: palette.mintTint,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            'Opsional',
                            style: AppText.labelSm.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Isi total patungan awal jika ingin langsung membagi tagihan per orang',
                      style: AppText.bodySm.copyWith(
                        color: palette.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      style: AppText.headlineMd.copyWith(
                        fontWeight: FontWeight.w800,
                        color: palette.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: '0',
                        prefixText: 'Rp ',
                        prefixStyle: AppText.headlineMd.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                        suffixIcon: _totalAmount > 0
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: _resetAmount,
                              )
                            : null,
                      ),
                      onChanged: (val) {
                        setState(() {
                          _totalAmount = CurrencyFormatter.parse(val);
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildQuickAmountChip('+50k', () => _addQuickAmount(50000), palette),
                        const SizedBox(width: 8),
                        _buildQuickAmountChip('+100k', () => _addQuickAmount(100000), palette),
                        const SizedBox(width: 8),
                        _buildQuickAmountChip('+200k', () => _addQuickAmount(200000), palette),
                        const SizedBox(width: 8),
                        _buildQuickAmountChip('Reset', _resetAmount, palette, isReset: true),
                      ],
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'Pembagian Patungan',
                      style: AppText.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: palette.surfaceLow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(
                                  () => _splitMethod = SplitMethod.equal),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _splitMethod == SplitMethod.equal
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Bagi Rata',
                                  style: AppText.labelLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: _splitMethod == SplitMethod.equal
                                        ? Colors.white
                                        : palette.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() => _splitMethod = SplitMethod.exact);
                                if (_customSharesTotal == 0 && _totalAmount > 0) {
                                  _applyEqualToCustomInputs();
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _splitMethod == SplitMethod.exact
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Per Orang (Kustom)',
                                  style: AppText.labelLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: _splitMethod == SplitMethod.exact
                                        ? Colors.white
                                        : palette.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_members.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Dibayar / Ditalangi oleh',
                        style: AppText.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: palette.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: palette.surfaceLow,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _members.any((m) => m.userId == _payerId)
                                ? _payerId
                                : _members.first.userId,
                            isExpanded: true,
                            dropdownColor: palette.card,
                            items: _members.map((m) {
                              return DropdownMenuItem<String>(
                                value: m.userId,
                                child: Text(
                                  m.userName,
                                  style: AppText.bodyMedium.copyWith(
                                    color: palette.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _payerId = val);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Group Members & Per-Person Split Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Anggota & Pembagian',
                      style: AppText.headlineSm.copyWith(
                          fontWeight: FontWeight.w800, color: palette.onSurface),
                    ),
                  ),
                  if (_splitMethod == SplitMethod.exact &&
                      _totalAmount > 0 &&
                      _participatingIds.isNotEmpty) ...[
                    TextButton.icon(
                      onPressed: _applyEqualToCustomInputs,
                      icon: const Icon(Icons.balance_rounded, size: 15),
                      label: const Text('Bagi Rata'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: palette.surfaceLow,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${_participatingIds.length}/${_members.length} ikut',
                      style: AppText.labelSm.copyWith(
                        color: palette.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Members List with per-person share
              ...List.generate(_members.length, (idx) {
                final mem = _members[idx];
                final isCreator = idx == 0;
                final isParticipating = _participatingIds.contains(mem.userId);
                final initial = mem.userName.isNotEmpty
                    ? mem.userName
                        .substring(0, mem.userName.length >= 2 ? 2 : 1)
                        .toUpperCase()
                    : 'ME';
                final shareAmount = _splitMethod == SplitMethod.equal
                    ? (isParticipating ? (equalShares[mem.userId] ?? 0.0) : 0.0)
                    : (isParticipating ? _getCustomShare(mem.userId) : 0.0);

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isParticipating && hasCustomOrTotal
                          ? AppColors.primaryContainer.withValues(alpha: 0.6)
                          : (isCreator ? AppColors.primaryContainer : palette.cardBorder),
                      width: isCreator ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            value: isParticipating,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _participatingIds.add(mem.userId);
                                } else {
                                  _participatingIds.remove(mem.userId);
                                }
                              });
                            },
                          ),
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isCreator
                                  ? AppColors.primary
                                  : AppColors.secondaryContainer.withValues(alpha: 0.7),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              initial,
                              style: TextStyle(
                                color: isCreator
                                    ? Colors.white
                                    : AppColors.onSecondaryContainer,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        mem.userName,
                                        style: AppText.titleMedium.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: palette.onSurface,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isCreator) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.secondaryContainer
                                              .withValues(alpha: 0.5),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Anda',
                                          style: AppText.labelSm.copyWith(
                                            fontSize: 10,
                                            color: AppColors.onSecondaryContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (mem.phoneNumber != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    mem.phoneNumber!,
                                    style: AppText.bodySm.copyWith(
                                      color: palette.onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (_splitMethod == SplitMethod.equal || !isParticipating)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  CurrencyFormatter.format(shareAmount, withSpace: true),
                                  style: AppText.labelLarge.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: isParticipating && shareAmount > 0
                                        ? AppColors.primary
                                        : palette.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  isParticipating ? 'bagian' : 'tidak ikut',
                                  style: AppText.bodySm.copyWith(
                                    fontSize: 10,
                                    color: palette.outline,
                                  ),
                                ),
                              ],
                            ),
                          if (!isCreator)
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppColors.error, size: 20),
                              onPressed: () {
                                setState(() => _removeMemberAt(idx));
                              },
                            ),
                        ],
                      ),
                      if (_splitMethod == SplitMethod.exact && isParticipating) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _customShareControllers[mem.userId],
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Nominal patungan ${mem.userName.split(' ').first}',
                            hintText: '0',
                            prefixText: 'Rp ',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ],
                  ),
                );
              }),

              if (hasCustomOrTotal) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.mintTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primaryContainer.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_splitMethod == SplitMethod.equal)
                        Row(
                          children: [
                            const Icon(Icons.calculate_outlined,
                                size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _participatingIds.isEmpty
                                    ? 'Pilih minimal 1 anggota untuk membagi nominal patungan.'
                                    : 'Total ${CurrencyFormatter.format(_totalAmount, withSpace: true)} dibagi rata ke ${_participatingIds.length} orang = ${CurrencyFormatter.format(_totalAmount / _participatingIds.length, withSpace: true)} / orang',
                                style: AppText.bodySm.copyWith(
                                  color: palette.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Icon(
                              customDiff.abs() < 1
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.info_outline_rounded,
                              size: 18,
                              color: customDiff.abs() < 1
                                  ? AppColors.primary
                                  : AppColors.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _totalAmount <= 0
                                    ? 'Total patungan per orang: ${CurrencyFormatter.format(customTotal, withSpace: true)}'
                                    : customDiff.abs() < 1
                                        ? 'Pembagian pas: ${CurrencyFormatter.format(customTotal, withSpace: true)} ✓'
                                        : 'Terbagi ${CurrencyFormatter.format(customTotal, withSpace: true)} dari ${CurrencyFormatter.format(_totalAmount, withSpace: true)} (selisih ${CurrencyFormatter.format(customDiff.abs(), withSpace: true)})',
                                style: AppText.bodySm.copyWith(
                                  color: palette.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (_totalAmount > 0 && customDiff.abs() >= 1 && customTotal > 0)
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _totalAmount = customTotal;
                                    _amountController.text =
                                        customTotal.round().toString();
                                  });
                                },
                                child: const Text('Samakan Total'),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Add member buttons row
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final existingPhones = _members
                            .map((m) => m.phoneNumber ?? '')
                            .where((p) => p.isNotEmpty)
                            .toSet();
                        final picked = await Navigator.push<List<ContactModel>>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SelectContactsScreen(
                              alreadySelectedPhones: existingPhones,
                            ),
                          ),
                        );
                        if (picked != null && picked.isNotEmpty && mounted) {
                          int addedCount = 0;
                          setState(() {
                            for (final c in picked) {
                              final alreadyExists = _members.any((m) =>
                                  (m.phoneNumber != null &&
                                      m.phoneNumber == c.phoneNumber) ||
                                  m.userName.toLowerCase() ==
                                      c.name.toLowerCase());
                              if (!alreadyExists) {
                                _registerMember(GroupMemberModel(
                                  id: 'mem-${DateTime.now().microsecondsSinceEpoch}-$addedCount',
                                  groupId: '',
                                  userId: 'user-${c.id}',
                                  userName: c.name,
                                  phoneNumber: c.phoneNumber,
                                ));
                                addedCount++;
                              }
                            }
                          });
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                addedCount > 0
                                    ? '$addedCount kontak ditambahkan ke grup'
                                    : 'Kontak yang dipilih sudah ada di grup',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.person_add_outlined, size: 16),
                      label: const Text('Dari Kontak'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        side: BorderSide(color: palette.cardBorder),
                        foregroundColor: palette.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showAddManualMemberDialog,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Nama Manual'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        side: BorderSide(color: palette.cardBorder),
                        foregroundColor: palette.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              if (FirebaseService.instance.isFirebaseActive) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _showInviteRegisteredUserDialog,
                    icon: const Icon(Icons.alternate_email_rounded, size: 16),
                    label: const Text('Undang Teman via Email / No. HP Terdaftar'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      side: BorderSide(
                        color: AppColors.primaryContainer.withValues(alpha: 0.5),
                      ),
                      foregroundColor: AppColors.primary,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // Primary CTA
              CustomButton(
                text: 'Buat Grup',
                icon: Icons.group_add_rounded,
                isLoading: _isSubmitting,
                onPressed: _createGroup,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildQuickAmountChip(
    String label,
    VoidCallback onTap,
    AppPalette palette, {
    bool isReset = false,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isReset ? palette.errorTint : palette.surfaceLow,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isReset
                  ? AppColors.error.withValues(alpha: 0.2)
                  : palette.cardBorder,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppText.labelSm.copyWith(
              fontWeight: FontWeight.w700,
              color: isReset ? AppColors.error : palette.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
