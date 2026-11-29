import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _gemAccent = Color(0xFF9B6DFF);

class GemWalletPage extends StatefulWidget {
  const GemWalletPage({super.key});
  @override
  State<GemWalletPage> createState() => _GemWalletPageState();
}

class _GemWalletPageState extends State<GemWalletPage> {
  late Future<void> _load;
  int _balance = 0;
  List<Map<String, dynamic>> _gifts = [];
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _topups = [];

  @override
  void initState() {
    super.initState();
    _load = _refresh();
  }

  Future<void> _refresh() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final wallet = await client.from('gem_wallets').select('balance')
        .eq('user_id', uid).maybeSingle();
    final gifts = await client.from('live_gifts').select('id,name,gem_cost,emoji')
        .eq('is_active', true).order('id');
    final transactions = await client.from('gem_transactions')
        .select('id,amount,transaction_type,description,created_at')
        .eq('user_id', uid).order('created_at', ascending: false).limit(20);
    final topups = await client.from('gem_topup_requests')
        .select('id,provider,amount_minor,currency,gems_requested,status,created_at')
        .eq('user_id', uid).order('created_at', ascending: false).limit(10);
    if (!mounted) return;
    setState(() {
      _balance = (wallet?['balance'] as num?)?.toInt() ?? 0;
      _gifts = List<Map<String, dynamic>>.from(gifts);
      _transactions = List<Map<String, dynamic>>.from(transactions);
      _topups = List<Map<String, dynamic>>.from(topups);
    });
  }

  String _providerName(String provider) => switch (provider) {
    'mastercard' => 'Mastercard',
    'qi_card' => 'Qi Card',
    'google_play' => 'Google Play',
    'zain_iraq' => 'Zain Iraq',
    'asiacell' => 'Asiacell',
    'korek' => 'Korek',
    _ => 'Other',
  };

  String _statusName(String status) => switch (status) {
    'pending' => 'بانتظار التحقق',
    'paid' => 'تم التأكيد',
    'failed' => 'مرفوض',
    'cancelled' => 'ملغي',
    'refunded' => 'مسترجع',
    _ => status,
  };

  Future<void> _requestTopup() async {
    final customGemsController = TextEditingController();
    final referenceController = TextEditingController();
    String provider = 'mastercard';
    int? selectedGems = 5;
    bool customSelected = false;
    bool submitting = false;

    const packages = <Map<String, int>>[
      {'gems': 5, 'price': 110},
      {'gems': 10, 'price': 220},
      {'gems': 20, 'price': 440},
      {'gems': 30, 'price': 660},
      {'gems': 40, 'price': 870},
      {'gems': 60, 'price': 1310},
      {'gems': 139, 'price': 3100},
      {'gems': 210, 'price': 4600},
    ];

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF09070E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refreshSheet) {
          final customCount = int.tryParse(customGemsController.text.trim()) ?? 0;
          final gems = customSelected ? customCount : (selectedGems ?? 0);
          Map<String, int>? package;
          for (final item in packages) {
            if (item['gems'] == selectedGems) {
              package = item;
              break;
            }
          }
          final amount = customSelected ? customCount * 22 : (package?['price'] ?? 0);
          final valid = gems > 0 && gems <= 10000000 && amount > 0;

          Widget packageTile(Map<String, int> item) {
            final active = !customSelected && selectedGems == item['gems'];
            return SizedBox(
              width: (MediaQuery.of(sheetContext).size.width - 68) / 3,
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: submitting ? null : () => refreshSheet(() {
                  selectedGems = item['gems'];
                  customSelected = false;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
                  decoration: BoxDecoration(
                    color: active ? const Color(0xFF32164D) : const Color(0xFF24212A),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: active ? _gemAccent : Colors.white.withValues(alpha: .07),
                      width: active ? 1.8 : 1,
                    ),
                    boxShadow: active ? [
                      BoxShadow(color: _gemAccent.withValues(alpha: .18), blurRadius: 14),
                    ] : [],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('${item['gems']}', style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w900)),
                      const SizedBox(width: 4),
                      const Icon(Icons.diamond_rounded, color: _gemAccent, size: 17),
                    ]),
                    const SizedBox(height: 5),
                    Text('${item['price']} د.ع', style: TextStyle(
                      fontSize: 11,
                      color: active ? Colors.white : Colors.white60,
                      fontWeight: active ? FontWeight.bold : FontWeight.normal,
                    )),
                  ]),
                ),
              ),
            );
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16, 12, 16, MediaQuery.of(sheetContext).viewInsets.bottom + 14,
              ),
              child: SizedBox(
                height: MediaQuery.of(sheetContext).size.height * .88,
                child: Column(children: [
                  Container(width: 42, height: 4,
                    decoration: BoxDecoration(color: Colors.white24,
                      borderRadius: BorderRadius.circular(8))),
                  const SizedBox(height: 15),
                  Row(children: [
                    const Icon(Icons.receipt_long_rounded, color: _gemAccent, size: 24),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('الحصول على جواهر',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
                    IconButton(
                      onPressed: submitting ? null : () => Navigator.pop(sheetContext, false),
                      icon: const Icon(Icons.close_rounded, color: Colors.white60),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  _walletCard(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('رصيد الجواهر الحالي',
                          style: TextStyle(color: Colors.white60, fontSize: 12)),
                        SizedBox(height: 5),
                        Text('رصيدك في VEDORO',
                          style: TextStyle(color: Colors.white38, fontSize: 10)),
                      ]),
                      Row(children: [
                        Text('$_balance', style: const TextStyle(
                          fontSize: 32, fontWeight: FontWeight.w900)),
                        const SizedBox(width: 6),
                        const Icon(Icons.diamond_rounded, color: _gemAccent, size: 27),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _walletCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            const Text('إعادة الشحن',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 5),
                            const Text('اختر باقة الجواهر المناسبة لك',
                              style: TextStyle(color: Colors.white60, fontSize: 11)),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 9,
                              children: [
                                ...packages.map(packageTile),
                                SizedBox(
                                  width: (MediaQuery.of(sheetContext).size.width - 58) * 2 / 3 + 8,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(15),
                                    onTap: submitting ? null : () => refreshSheet(() {
                                      customSelected = true;
                                      selectedGems = null;
                                    }),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 160),
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: customSelected
                                          ? const Color(0xFF32164D) : const Color(0xFF24212A),
                                        borderRadius: BorderRadius.circular(15),
                                        border: Border.all(
                                          color: customSelected ? _gemAccent : Colors.white.withValues(alpha: .08),
                                          width: customSelected ? 1.8 : 1,
                                        ),
                                      ),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                                          const Icon(Icons.tune_rounded, color: _gemAccent, size: 18),
                                          const SizedBox(width: 6),
                                          const Text('تحديد العدد',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        ]),
                                        const SizedBox(height: 9),
                                        TextField(
                                          controller: customGemsController,
                                          enabled: !submitting,
                                          keyboardType: TextInputType.number,
                                          textAlign: TextAlign.center,
                                          onTap: () {
                                            if (!customSelected) {
                                              refreshSheet(() {
                                                customSelected = true;
                                                selectedGems = null;
                                              });
                                            }
                                          },
                                          onChanged: (_) => refreshSheet(() {}),
                                          decoration: InputDecoration(
                                            hintText: 'اكتب عدد الجواهر',
                                            hintStyle: const TextStyle(fontSize: 11, color: Colors.white54),
                                            prefixIcon: const Icon(Icons.diamond_outlined,
                                              color: _gemAccent, size: 19),
                                            filled: true,
                                            fillColor: const Color(0xFF100C16),
                                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: BorderSide(color: _gemAccent.withValues(alpha: .55)),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: const BorderSide(color: _gemAccent, width: 1.6),
                                            ),
                                          ),
                                        ),
                                        if (customSelected && customCount > 0)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 6),
                                            child: Text('السعر التقديري: $amount د.ع',
                                              style: const TextStyle(color: _gemAccent, fontSize: 10)),
                                          ),
                                      ]),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ]),
                        ),
                        const SizedBox(height: 14),
                        _walletCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            const Text('طريقة الدفع',
                              textAlign: TextAlign.right,
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 7),
                            DropdownButtonFormField<String>(
                              value: provider,
                              isExpanded: true,
                              decoration: InputDecoration(
                                filled: true, fillColor: const Color(0xFF100C16),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12)),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'mastercard', child: Text('Mastercard')),
                                DropdownMenuItem(value: 'qi_card', child: Text('Qi Card')),
                                DropdownMenuItem(value: 'google_play', child: Text('Google Play')),
                                DropdownMenuItem(value: 'zain_iraq', child: Text('رصيد زين العراق')),
                                DropdownMenuItem(value: 'asiacell', child: Text('رصيد آسياسيل')),
                                DropdownMenuItem(value: 'korek', child: Text('رصيد كورك')),
                                DropdownMenuItem(value: 'other', child: Text('طريقة أخرى')),
                              ],
                              onChanged: submitting ? null : (value) {
                                if (value != null) refreshSheet(() => provider = value);
                              },
                            ),
                            const SizedBox(height: 9),
                            TextField(
                              controller: referenceController,
                              enabled: !submitting,
                              textAlign: TextAlign.right,
                              decoration: InputDecoration(
                                labelText: 'رقم الإيصال / مرجع الدفع (اختياري)',
                                filled: true, fillColor: const Color(0xFF100C16),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                            const SizedBox(height: 9),
                            const Text(
                              'طلب الشحن يخضع للمراجعة اليدوية. لا تدخل رقم بطاقتك أو الرقم السري هنا.',
                              textAlign: TextAlign.right,
                              style: TextStyle(color: Colors.white54, fontSize: 10),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _gemAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                      ),
                      onPressed: submitting ? null : () async {
                        if (!valid) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('اختر باقة أو أدخل عدداً صحيحاً من الجواهر')),
                          );
                          return;
                        }
                        refreshSheet(() => submitting = true);
                        try {
                          await Supabase.instance.client.rpc('create_gem_topup_request', params: {
                            'p_provider': provider,
                            'p_amount_minor': amount,
                            'p_currency': 'IQD',
                            'p_gems': gems,
                            'p_provider_reference': referenceController.text.trim().isEmpty
                              ? null : referenceController.text.trim(),
                          });
                          if (sheetContext.mounted) Navigator.pop(sheetContext, true);
                        } catch (e) {
                          refreshSheet(() => submitting = false);
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تعذر إرسال طلب الشحن: $e')),
                          );
                        }
                      },
                      icon: submitting
                        ? const SizedBox(width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.diamond_rounded),
                      label: Text(submitting ? 'جارٍ إرسال الطلب...' : 'متابعة الشحن',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );

    customGemsController.dispose();
    referenceController.dispose();
    if (result == true && mounted) {
      await _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرسال طلب الشحن للمراجعة')),
      );
    }
  }

  void _showInfo(String title, String message) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171020),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 42, height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8))),
            const SizedBox(height: 18),
            Icon(Icons.auto_awesome_rounded, color: _gemAccent, size: 34),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.6)),
          ]),
        ),
      ),
    );
  }

  void _showLedger() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF130D1B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false, initialChildSize: .72, maxChildSize: .92, minChildSize: .45,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
          children: [
            Center(child: Container(width: 42, height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)))),
            const SizedBox(height: 18),
            const Text('المعاملات', textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            const Text('طلبات الشحن', style: TextStyle(color: _gemAccent, fontWeight: FontWeight.bold)),
            if (_topups.isEmpty)
              const Padding(padding: EdgeInsets.all(18), child: Text('لا توجد طلبات شحن بعد', textAlign: TextAlign.center))
            else
              ..._topups.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(backgroundColor: Color(0x332D1B45),
                  child: Icon(Icons.receipt_long_rounded, color: _gemAccent)),
                title: Text('${item['gems_requested']} 💎 عبر ${_providerName(item['provider'].toString())}'),
                subtitle: Text('${item['amount_minor']} د.ع • ${_statusName(item['status'].toString())}'),
              )),
            const Divider(color: Colors.white12, height: 28),
            const Text('سجل حركة الجواهر', style: TextStyle(color: _gemAccent, fontWeight: FontWeight.bold)),
            if (_transactions.isEmpty)
              const Padding(padding: EdgeInsets.all(18), child: Text('لا توجد حركات مسجلة بعد', textAlign: TextAlign.center))
            else
              ..._transactions.map((item) {
                final amount = (item['amount'] as num).toInt();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(amount >= 0 ? Icons.add_circle_outline : Icons.remove_circle_outline,
                    color: amount >= 0 ? Colors.greenAccent : Colors.redAccent),
                  title: Text(item['description']?.toString() ?? item['transaction_type'].toString()),
                  trailing: Text('${amount > 0 ? '+' : ''}$amount 💎',
                    style: TextStyle(color: amount >= 0 ? Colors.greenAccent : Colors.redAccent,
                      fontWeight: FontWeight.bold)),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _walletShortcut({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1522),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gemAccent.withValues(alpha: .20)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 55, height: 55,
          decoration: BoxDecoration(
            color: _gemAccent.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _gemAccent.withValues(alpha: .35)),
          ),
          child: Icon(icon, color: _gemAccent, size: 27),
        ),
        const SizedBox(height: 10),
        Text(title, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    ),
  );

  Widget _walletCard({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) =>
      Container(
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0xFF17121D),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _gemAccent.withValues(alpha: .28)),
          boxShadow: [
            BoxShadow(color: _gemAccent.withValues(alpha: .07), blurRadius: 20, spreadRadius: 1),
          ],
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF08060D),
    appBar: AppBar(
      backgroundColor: const Color(0xFF08060D),
      elevation: 0,
      centerTitle: true,
      title: const Text('المحفظة', style: TextStyle(fontWeight: FontWeight.w800)),
      leading: IconButton(
        tooltip: 'إعدادات المحفظة',
        onPressed: () => _showInfo('إعدادات المحفظة',
          'يمكنك متابعة رصيد الجواهر وطلبات الشحن وسجل الحركات من هذه الصفحة.'),
        icon: const Icon(Icons.settings_outlined, color: Colors.white),
      ),
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: () => setState(() => _load = _refresh()),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<void>(
      future: _load,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && _gifts.isEmpty) {
          return const Center(child: CircularProgressIndicator(color: _gemAccent));
        }
        if (snapshot.hasError && _gifts.isEmpty) {
          return Center(child: Text('تعذر تحميل المحفظة: ${snapshot.error}'));
        }
        final lastTopup = _topups.isEmpty ? null : _topups.first;
        return RefreshIndicator(
          color: _gemAccent,
          backgroundColor: const Color(0xFF17121D),
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
            children: [
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.diamond_rounded, color: _gemAccent, size: 24),
                const SizedBox(width: 8),
                const Text('VEDORO', style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
              ]),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('الرصيد المقدر USD',
                  style: TextStyle(fontSize: 16, color: Colors.white70)),
                const SizedBox(width: 8),
                const Icon(Icons.visibility_outlined, color: _gemAccent, size: 19),
              ]),
              const SizedBox(height: 4),
              const Text('0.00', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
              const SizedBox(height: 5),
              const Text('لا يوجد رصيد نقدي قابل للسحب حالياً',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: Colors.white38)),
              const SizedBox(height: 24),
              _walletCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        const Text('الجواهر', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        const SizedBox(width: 6),
                        const Icon(Icons.diamond_rounded, color: _gemAccent, size: 18),
                      ]),
                      const SizedBox(height: 4),
                      Text('$_balance', style: const TextStyle(
                        fontSize: 31, fontWeight: FontWeight.w900, color: Colors.white)),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Container(width: 1, height: 55, color: _gemAccent.withValues(alpha: .45)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _gemAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _requestTopup,
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text('الحصول على جواهر',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              InkWell(
                onTap: _showLedger,
                borderRadius: BorderRadius.circular(18),
                child: _walletCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                  child: Row(children: [
                    const Icon(Icons.chevron_left_rounded, color: Colors.white70),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lastTopup == null
                          ? 'عرض سجل الشحن والحركات'
                          : 'آخر طلب: ${lastTopup['amount_minor']} د.ع',
                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ),
                    const Text('المعاملات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(width: 10),
                    const Icon(Icons.receipt_long_rounded, color: _gemAccent, size: 23),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () => _showInfo('VEDORO LIVE FEST',
                  'شارك في البثوث والفعاليات القادمة واجمع الجواهر والمكافآت عند إطلاق نظام الفعاليات.'),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.centerRight, end: Alignment.centerLeft,
                      colors: [Color(0xFF28113F), Color(0xFF120C1B), Color(0xFF35134D)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _gemAccent.withValues(alpha: .55)),
                    boxShadow: [BoxShadow(color: _gemAccent.withValues(alpha: .12), blurRadius: 18)],
                  ),
                  child: Row(children: [
                    Container(
                      width: 65, height: 65,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _gemAccent.withValues(alpha: .18),
                      ),
                      child: const Icon(Icons.emoji_events_rounded, color: _gemAccent, size: 38),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      const Text('VEDORO LIVE FEST',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 5),
                      const Text('احصل على مكافآت من خلال المهام اليومية',
                        textAlign: TextAlign.right,
                        style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
                    ])),
                    const Icon(Icons.chevron_left_rounded, color: Colors.white70),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              _walletCard(
                padding: const EdgeInsets.all(14),
                child: GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  childAspectRatio: .92,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  children: [
                    _walletShortcut(
                      icon: Icons.event_available_rounded, title: 'الفعاليات',
                      onTap: () => _showInfo('فعاليات VEDORO',
                        'سيتم عرض المسابقات والفعاليات ومواعيدها هنا عند إطلاقها.')),
                    _walletShortcut(
                      icon: Icons.bar_chart_rounded, title: 'الربح',
                      onTap: _showLedger),
                    _walletShortcut(
                      icon: Icons.redeem_rounded, title: 'مكافآت LIVE',
                      onTap: () => _showInfo('مكافآت LIVE',
                        'ستظهر هنا مكافآت البث المباشر والهدايا بعد تفعيل نظام المكافآت.')),
                    _walletShortcut(
                      icon: Icons.workspace_premium_outlined, title: 'مدير الاشتراكات',
                      onTap: () => _showInfo('مدير الاشتراكات',
                        'لا توجد اشتراكات مدفوعة مفعّلة في VEDORO حالياً.')),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.diamond_outlined, color: _gemAccent, size: 17),
                SizedBox(width: 6),
                Text('VEDORO', style: TextStyle(
                  color: _gemAccent, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
              ]),
              const SizedBox(height: 8),
              const Text(
                'الجواهر رصيد افتراضي داخل VEDORO وتُستخدم للهدايا والميزات داخل التطبيق. لا تمثل قيمة نقدية ولا يمكن سحبها حالياً.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38, fontSize: 10, height: 1.6),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    ),
  );
}
