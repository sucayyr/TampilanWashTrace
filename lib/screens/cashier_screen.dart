import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../api/business_api.dart';
import '../api/errors.dart';
import '../api/models.dart';
import '../auth/models.dart';
import 'label_dialog.dart';

const _blue = Color(0xFF2563EB);
const _card = Color(0xCC334155);

class CashierScreen extends StatefulWidget {
  const CashierScreen({super.key, required this.api});

  final BusinessApi api;

  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _weightController = TextEditingController();
  final _noteController = TextEditingController();
  final _priceController = TextEditingController();

  List<Service> _services = [];
  String? _selectedServiceId;
  String? _serviceError;
  String? _formError;
  bool _loadingServices = true;
  bool _submitting = false;
  bool _priceEdited = false;
  DateTime _readyAt = DateTime.now().add(const Duration(days: 1));

  /// Key idempotensi pesanan yang sedang dikirim. Dipakai ulang bila pengguna
  /// mencoba lagi setelah error jaringan agar pesanan tidak tercatat ganda;
  /// dibuang setelah sukses atau saat isi form harus diperbaiki.
  String? _pendingKey;

  @override
  void initState() {
    super.initState();
    _weightController.addListener(_refreshCalculatedPrice);
    _priceController.addListener(() => _priceEdited = true);
    _loadServices();
  }

  void _refreshCalculatedPrice() {
    if (!mounted) return;
    setState(() {
      if (!_priceEdited && _selectedService?.pricePerKg != null) {
        _priceController.text = _calculatedTotal > 0 ? '$_calculatedTotal' : '';
      }
    });
  }

  num get _inputAmount {
    final text = _weightController.text.trim().replaceAll(',', '.');
    return double.tryParse(text) ?? 0;
  }

  Service? get _selectedService => _services.where((s) => s.id == _selectedServiceId).firstOrNull;
  int get _calculatedTotal => ((_selectedService?.pricePerKg ?? 0) * _inputAmount).round();
  int get _totalRupiah => int.tryParse(_priceController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _weightController.dispose();
    _noteController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _loadServices() async {
    setState(() {
      _loadingServices = true;
      _serviceError = null;
    });
    try {
      final services = await widget.api.services();
      if (!mounted) return;
      setState(() {
        _services = services;
        if (!services.any((s) => s.id == _selectedServiceId)) {
          _selectedServiceId = services.isEmpty ? null : services.first.id;
        }
        _priceEdited = false;
        _priceController.text = _calculatedTotal > 0 ? '$_calculatedTotal' : '';
        _loadingServices = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingServices = false;
        _serviceError = apiErrorText(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingServices = false;
        _serviceError = 'Gagal memuat layanan dari WashTrace API.';
      });
    }
  }

  Future<void> _pickReadyAt() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _readyAt,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: _pickerTheme,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_readyAt),
      builder: _pickerTheme,
    );
    if (time == null || !mounted) return;
    setState(() {
      _readyAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Widget _pickerTheme(BuildContext context, Widget? child) => Theme(
    data: Theme.of(context).copyWith(
      colorScheme: const ColorScheme.dark(
        primary: _blue,
        surface: Color(0xFF1E293B),
      ),
    ),
    child: child!,
  );

  Future<void> _createOrder() async {
    FocusScope.of(context).unfocus();
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final kilograms = double.tryParse(
      _weightController.text.trim().replaceAll(',', '.'),
    );
    final grams = kilograms == null ? null : (kilograms * 1000).round();

    String? error;
    if (name.isEmpty) {
      error = 'Nama pelanggan wajib diisi.';
    } else if (phone.isEmpty) {
      error = 'Nomor WhatsApp wajib diisi.';
    } else if (grams == null || grams < 1 || grams > 1000000) {
      error = 'Masukkan berat cucian yang valid.';
    } else if (_selectedServiceId == null) {
      error = 'Pilih layanan dari daftar API.';
    } else if (_totalRupiah < 0 || _priceController.text.trim().isEmpty) {
      error = 'Masukkan total harga yang valid.';
    }
    if (error != null) {
      setState(() => _formError = error);
      return;
    }

    setState(() {
      _formError = null;
      _submitting = true;
    });
    final key = _pendingKey ??= newIdempotencyKey();
    try {
      final order = await widget.api.createOrder(
        NewOrder(
          customerName: name,
          whatsappNumber: phone,
          // Sementara true karena desain Form Kasir belum menyediakan opt-in.
          whatsappOptIn: true,
          weightGrams: grams!,
          serviceId: _selectedServiceId!,
          estimatedReadyAt: _readyAt,
          totalRupiah: _totalRupiah,
          notes: _noteController.text.trim(),
        ),
        idempotencyKey: key,
      );
      _pendingKey = null;
      if (!mounted) return;
      _nameController.clear();
      _phoneController.clear();
      _weightController.clear();
      _noteController.clear();
      _priceController.clear();
      _priceEdited = false;
      await _showCreated(order);
    } on ApiException catch (error) {
      // Error jaringan/server sibuk: key dipertahankan untuk retry aman.
      // Error lain berarti isi form harus diubah, jadi pakai key baru.
      if (!error.isTransient) _pendingKey = null;
      if (mounted) setState(() => _formError = apiErrorText(error));
    } catch (_) {
      if (mounted) {
        setState(() => _formError = 'Pesanan tidak dapat dikirim. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(17, 19, 17, 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Text('WashTrace Kasir', style: _text(20)),
        ),
        const SizedBox(height: 45),
        Row(
          children: [
            SvgPicture.asset(
              'assets/figma/cashier_order.svg',
              width: 19,
              height: 19,
            ),
            const SizedBox(width: 5),
            Text('Buat Pesanan Baru :', style: _text(16)),
          ],
        ),
        const SizedBox(height: 8),
        Text('Masukan detail lengkap cucian pelanggan', style: _text(12)),
        const SizedBox(height: 26),
        Text('Catatan Khusus :', style: _text(12, italic: true)),
        const SizedBox(height: 5),
        SizedBox(
          height: 32,
          child: _input(
            controller: _noteController,
            hint: 'Noda saus di kerah',
            maxLength: 1000,
          ),
        ),
        const SizedBox(height: 25),
        _label('Nama Pelanggan'),
        const SizedBox(height: 8),
        _input(controller: _nameController, hint: 'Nama pelanggan'),
        const SizedBox(height: 20),
        _label('Nomor WhatsApp'),
        const SizedBox(height: 8),
        _input(
          controller: _phoneController,
          hint: '085-xxxx-xx',
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 12),
        _label('Berat Pakaian'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _input(
                controller: _weightController,
                hint: '20',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 42,
              child: Center(child: Text('Kg', style: _text(13))),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _label('Kategori Layanan'),
        const SizedBox(height: 14),
        if (_loadingServices)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else if (_serviceError != null)
          Row(
            children: [
              Expanded(child: Text(_serviceError!, style: _text(11))),
              IconButton(
                onPressed: _loadServices,
                tooltip: 'Muat ulang layanan',
                icon: const Icon(Icons.refresh, color: Colors.white),
              ),
            ],
          )
        else if (_services.isEmpty)
          Text('Belum ada layanan tersedia di WashTrace API.', style: _text(11))
        else
          Wrap(
            spacing: 20,
            runSpacing: 20,
            children: [
              for (final service in _services)
                _servicePill(
                  service.name,
                  service.id == _selectedServiceId,
                  () => setState(() {
                    _selectedServiceId = service.id;
                    _priceEdited = false;
                    _priceController.text = _calculatedTotal > 0 ? '$_calculatedTotal' : '';
                  }),
                ),
            ],
          ),
        const SizedBox(height: 24),
        _label('Total Harga (Rp)'),
        const SizedBox(height: 8),
        _input(
          controller: _priceController,
          hint: _calculatedTotal > 0 ? '$_calculatedTotal' : 'Masukkan total harga',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 24),
        _label('Estimasi Selesai'),
        const SizedBox(height: 8),
        Row(
          children: [
            _dateBox(_formatDate(_readyAt), 121),
            const SizedBox(width: 20),
            _dateBox(_formatTime(_readyAt), 74),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _pickReadyAt,
              tooltip: 'Pilih waktu selesai',
              icon: const Icon(
                Icons.calendar_month,
                size: 18,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        if (_formError != null) ...[
          const SizedBox(height: 12),
          Text(_formError!, style: _text(11, color: const Color(0xFFFFB4AB))),
        ],
        const SizedBox(height: 24),
        Center(
          child: SizedBox(
            width: 281,
            height: 38,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onPressed: _submitting ? null : _createOrder,
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.qr_code_2, size: 18),
              label: Text(
                _submitting ? 'MENGIRIM PESANAN...' : 'CETAK QR CODE TAG',
                style: _text(12),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _showCreated(Order order) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Pesanan berhasil dibuat'),
      content: Text(
        order.code == null
            ? 'Pesanan tersimpan di WashTrace API.'
            : 'Nomor pesanan: ${order.code}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Selesai'),
        ),
        // Tambahan: cetak QR tag untuk discan staff operasional.
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            showLabelDialog(context, widget.api, order.id);
          },
          child: const Text('Cetak Label'),
        ),
      ],
    ),
  );

  Widget _label(String value) => Text(value, style: _text(15));

  Widget _input({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    int? maxLength,
  }) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    maxLength: maxLength,
    style: const TextStyle(color: Colors.white, fontSize: 13),
    decoration: InputDecoration(
      hintText: hint,
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      filled: true,
      fillColor: _card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(5),
        borderSide: BorderSide.none,
      ),
    ),
  );

  Widget _servicePill(String label, bool selected, VoidCallback onTap) =>
      SizedBox(
        width: 150,
        height: 38,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: selected ? _blue : _card,
            shape: const StadiumBorder(),
          ),
          onPressed: onTap,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text(13),
          ),
        ),
      );

  Widget _dateBox(String value, double width) => InkWell(
    onTap: _pickReadyAt,
    borderRadius: BorderRadius.circular(5),
    child: Container(
      width: width,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(value, style: _text(11)),
    ),
  );

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final suffix = date.hour < 12 ? 'AM' : 'PM';
    return '${hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')} $suffix';
  }
}

TextStyle _text(
  double size, {
  Color color = Colors.white,
  bool italic = false,
}) => TextStyle(
  fontSize: size,
  color: color,
  fontStyle: italic ? FontStyle.italic : FontStyle.normal,
  height: 1.15,
);
