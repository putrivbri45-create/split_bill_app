import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../config/theme.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../data/contact_repository.dart';
import '../../domain/models/contact_model.dart';

class SelectContactsScreen extends StatefulWidget {
  final Set<String> alreadySelectedPhones;
  final ContactRepository? contactRepository;

  const SelectContactsScreen({
    super.key,
    this.alreadySelectedPhones = const {},
    this.contactRepository,
  });

  @override
  State<SelectContactsScreen> createState() => _SelectContactsScreenState();
}

class _SelectContactsScreenState extends State<SelectContactsScreen> {
  late final ContactRepository _contactRepo =
      widget.contactRepository ?? ContactRepositoryImpl();
  final TextEditingController _searchController = TextEditingController();

  List<ContactModel> _contacts = [];
  final Set<String> _selectedIds = {};
  bool _isLoading = true;
  bool _isImportingDevice = false;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    setState(() => _isLoading = true);
    final list = await _contactRepo.getSavedContacts();
    if (!mounted) return;
    setState(() {
      _contacts = list;
      _isLoading = false;
    });
  }

  Future<void> _importFromDevice() async {
    final isNativeMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);
    if (!isNativeMobile) {
      await _showAddContactDialog();
      return;
    }

    setState(() => _isImportingDevice = true);
    try {
      final imported = await _contactRepo.importDeviceContacts();
      await _loadContacts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              imported.isEmpty
                  ? 'Tidak ada kontak baru yang ditemukan di perangkat'
                  : '${imported.length} kontak berhasil diimpor dari perangkat!',
            ),
            backgroundColor: AppColors.primaryContainer,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tidak dapat mengakses kontak HP: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isImportingDevice = false);
    }
  }

  Future<void> _showAddContactDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    final saved = await showDialog<ContactModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Kontak Pribadi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Kontak',
                hintText: 'Contoh: Rina Kartika',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor HP / WhatsApp',
                hintText: '0812-3456-7890',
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
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final phone = phoneCtrl.text.trim();
              if (name.isEmpty || phone.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Nama dan nomor HP wajib diisi')),
                );
                return;
              }
              final created = await _contactRepo.saveContact(
                name: name,
                phoneNumber: phone,
              );
              if (ctx.mounted) Navigator.pop(ctx, created);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved != null) {
      await _loadContacts();
      if (mounted) {
        setState(() => _selectedIds.add(saved.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kontak "${saved.name}" disimpan dan dipilih')),
        );
      }
    }
  }

  List<ContactModel> get _filteredContacts {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _contacts;
    return _contacts.where((c) {
      return c.name.toLowerCase().contains(q) ||
          c.phoneNumber.toLowerCase().contains(q);
    }).toList();
  }

  void _confirmSelection() {
    final chosen = _contacts.where((c) => _selectedIds.contains(c.id)).toList();
    if (chosen.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih minimal 1 kontak untuk ditambahkan')),
      );
      return;
    }
    Navigator.pop(context, chosen);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final filtered = _filteredContacts;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Pilih Kontak',
          style: AppText.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.onSurface,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: _isImportingDevice
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.import_contacts_rounded),
            tooltip: 'Impor dari Kontak Perangkat',
            onPressed: _isImportingDevice ? null : _importFromDevice,
          ),
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            tooltip: 'Tambah Kontak Baru',
            onPressed: _showAddContactDialog,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Cari kontak...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isImportingDevice ? null : _importFromDevice,
                          icon: const Icon(Icons.contact_phone_outlined, size: 16),
                          label: const Text('Impor Kontak HP'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(40),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showAddContactDialog,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Kontak Baru'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(40),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? Center(
                          child: Text(
                            'Kontak tidak ditemukan',
                            style: AppText.bodyMedium.copyWith(color: palette.onSurfaceVariant),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final contact = filtered[index];
                            final isSelected = _selectedIds.contains(contact.id);
                            final alreadyInGroup = widget.alreadySelectedPhones
                                .contains(contact.phoneNumber);

                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedIds.remove(contact.id);
                                  } else {
                                    _selectedIds.add(contact.id);
                                  }
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: palette.card,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primaryContainer
                                        : palette.cardBorder,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                  boxShadow: AppShadows.card,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: palette.mintTint,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        contact.initial,
                                        style: AppText.titleMedium.copyWith(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  contact.name,
                                                  style: AppText.titleMedium.copyWith(
                                                    color: palette.onSurface,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (alreadyInGroup) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: palette.surfaceLow,
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    'Di grup',
                                                    style: AppText.labelSm.copyWith(
                                                      fontSize: 9,
                                                      color: palette.onSurfaceVariant,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            contact.phoneNumber,
                                            style: AppText.bodySm.copyWith(
                                              color: palette.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Checkbox(
                                      value: isSelected,
                                      onChanged: (v) {
                                        setState(() {
                                          if (v == true) {
                                            _selectedIds.add(contact.id);
                                          } else {
                                            _selectedIds.remove(contact.id);
                                          }
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: CustomButton(
                text: _selectedIds.isEmpty
                    ? 'Tambahkan Kontak'
                    : 'Tambahkan Kontak (${_selectedIds.length})',
                onPressed: _confirmSelection,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

