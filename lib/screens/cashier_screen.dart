import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../api/business_api.dart';
import '../auth/models.dart';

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
  final _priceController = TextEditingController();
  final _noteController = TextEditingController();

  List<Map<String, dynamic>> _services = [];
  String? _selectedServiceId;
  String? _serviceError;
  String? _formError;
  bool _loadingServices = true;
  bool _submitting = false;
  bool _whatsappOptIn = false;
  DateTime _readyAt = DateTime.now().add(const Duration(days: 1));

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _weightController.dispose();
    _priceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadServices() async {
    setState(() {
      _loadingServices = true;
      _serviceError = null;
    });
    try {
      final response = await widget.api.services();
      final source = response is List
          ? response
          : response is Map
          ? response['services'] ?? response['items']
          : null;
      final services = source is List
          ? source
                .whereType<Map>()
                .map((value) => Map<String, dynamic>.from(value))
                .where(
                  (value) =>
                      value['id'] != null && value['name'] is String,
                )
                .toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _services = services;
        _selectedServiceId ??= services.isEmpty
            ? null
            : services.first['id'].toString();
        _loadingServices = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingServices = false;
        _serviceError = error.message;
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
    final kilograms = double.tryParse(_weightController.text.trim());
    final grams = kilograms == null ? null : (kilograms * 1000).round();
    final price = int.tryParse(
      _priceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );

    String? error;
    if (name.isEmpty) {
      error = 'Nama pelanggan wajib diisi.';
    } else if (phone.isEmpty) {
      error = 'Nomor WhatsApp wajib diisi.';
    } else if (grams == null || grams < 1 || grams > 1000000) {
      error = 'Masukkan berat cucian yang valid.';
    } else if (_selectedServiceId == null) {
      error = 'Pilih layanan dari daftar API.';
    } else if (price == null || price < 0 || price > 1000000000) {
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
    try {
      final result = await widget.api.createOrder({
        'customer_name': name,
        'whatsapp_number': phone,
        'whatsapp_opt_in': _whatsappOptIn,
        'weight_grams': grams,
        'service_id': _selectedServiceId,
        'estimated_ready_at': _readyAt.toUtc().toIso8601String(),
        'notes': _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        'total_rupiah': price,
      });
      if (!mounted) return;
      final order = result is Map
          ? (result['order'] is Map ? result['order'] as Map : result)
          : null;
      final reference = order?['order_number'] ?? order?['public_code'];
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pesanan berhasil dibuat'),
          content: Text(
            reference == null
                ? 'Pesanan tersimpan di WashTrace API.'
                : 'Nomor pesanan: $reference',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Selesai'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      _nameController.clear();
      _phoneController.clear();
      _weightController.clear();
      _priceController.clear();
      _noteController.clear();
      setState(() => _whatsappOptIn = false);
    } on ApiException catch (error) {
      if (mounted) setState(() => _formError = error.message);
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
        Row(
          children: [
            SizedBox(
              width: 30,
              height: 32,
              child: Checkbox(
                value: _whatsappOptIn,
                onChanged: (value) =>
                    setState(() => _whatsappOptIn = value ?? false),
                activeColor: _blue,
                side: const BorderSide(color: Colors.white70),
              ),
            ),
            const SizedBox(width: 5),
            Text('Pelanggan menyetujui notifikasi WhatsApp', style: _text(10)),
          ],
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
            SizedBox(width: 42, child: Center(child: Text('Kg', style: _text(13)))),
          ],
        ),
        const SizedBox(height: 20),
        _label('Total Harga (Rp)'),
        const SizedBox(height: 8),
        _input(
          controller: _priceController,
          hint: 'Contoh: 24000',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 22),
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
                  service['name'].toString(),
                  service['id'].toString() == _selectedServiceId,
                  () => setState(
                    () => _selectedServiceId = service['id'].toString(),
                  ),
                ),
            ],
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
              icon: const Icon(Icons.calendar_month, size: 18, color: Colors.white70),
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
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _text(13)),
        ),
      );

  Widget _dateBox(String value, double width) => InkWell(
    onTap: _pickReadyAt,
    borderRadius: BorderRadius.circular(5),
    child: Container(
      width: width,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(5)),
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
