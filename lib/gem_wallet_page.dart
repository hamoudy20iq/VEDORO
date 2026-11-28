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
    final amountController = TextEditingController();
    final gemsController = TextEditingController();
    final referenceController = TextEditingController();
    String provider = 'mastercard';
    bool submitting = false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refreshDialog) => AlertDialog(
          title: const Text('طلب شحن 💎'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: provider,
                decoration: const InputDecoration(labelText: 'طريقة الدفع'),
                items: const [
                  DropdownMenuItem(value: 'mastercard', child: Text('Mastercard')),
                  DropdownMenuItem(value: 'qi_card', child: Text('Qi Card')),
                  DropdownMenuItem(value: 'google_play', child: Text('Google Play')),
                  DropdownMenuItem(value: 'zain_iraq', child: Text('رصيد زين العراق')),
                  DropdownMenuItem(value: 'asiacell', child: Text('رصيد آسياسيل')),
                  DropdownMenuItem(value: 'korek', child: Text('رصيد كورك')),
                  DropdownMenuItem(value: 'other', child: Text('طريقة أخرى')),
                ],
                onChanged: (value) { if (value != null) refreshDialog(() => provider = value); },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'المبلغ المدفوع بالدينار العراقي'),
              ),
              TextField(
                controller: gemsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'عدد 💎 المطلوب'),
              ),
              TextField(
                controller: referenceController,
                decoration: const InputDecoration(labelText: 'رقم الإيصال / مرجع الدفع (اختياري)'),
              ),
              const SizedBox(height: 10),
              const Text(
                'هذا طلب مراجعة يدوي. لن يُضاف الرصيد إلا بعد التحقق من الدفع. لا تكتب رقم البطاقة أو الرقم السري هنا.',
                style: TextStyle(fontSize: 12, color: Colors.orangeAccent),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: submitting ? null : () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: submitting ? null : () async {
                final amount = int.tryParse(amountController.text.trim());
                final gems = int.tryParse(gemsController.text.trim());
                if (amount == null || amount < 1 || gems == null || gems < 1 || gems > 10000000) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('أدخل مبلغاً وعدداً صحيحين')),
                  );
                  return;
                }
                refreshDialog(() => submitting = true);
                try {
                  await Supabase.instance.client.rpc('create_gem_topup_request', params: {
                    'p_provider': provider,
                    'p_amount_minor': amount,
                    'p_currency': 'IQD',
                    'p_gems': gems,
                    'p_provider_reference': referenceController.text.trim().isEmpty
                        ? null : referenceController.text.trim(),
                  });
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                } catch (e) {
                  refreshDialog(() => submitting = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تعذر إرسال الطلب: $e')),
                  );
                }
              },
              child: submitting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('إرسال الطلب'),
            ),
          ],
        ),
      ),
    );
    amountController.dispose();
    gemsController.dispose();
    referenceController.dispose();
    if (result == true && mounted) {
      await _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرسال طلب الشحن للمراجعة')),
      );
    }
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
    child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('محفظة 💎'),
      actions: [IconButton(onPressed: () => setState(() => _load = _refresh()), icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<void>(
      future: _load,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && _gifts.isEmpty) {
          return const Center(child: CircularProgressIndicator(color: _gemAccent));
        }
        if (snapshot.hasError && _gifts.isEmpty) {
          return Center(child: Text('تعذر تحميل المحفظة: \${snapshot.error}'));
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF39266B), Color(0xFF171720)]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(children: [
                  const Text('رصيدك', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text('💎 \$_balance', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white)),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _requestTopup,
                      icon: const Icon(Icons.add_card_rounded),
                      label: const Text('طلب شحن 💎'),
                    ),
                  ),
                ]),
              ),
              _section('طرق الدفع المتاحة لطلب الشحن'),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  Chip(label: Text('Mastercard')),
                  Chip(label: Text('Qi Card')),
                  Chip(label: Text('Google Play')),
                  Chip(label: Text('Zain')),
                  Chip(label: Text('Asiacell')),
                  Chip(label: Text('Korek')),
                ]),
              ),
              _section('الهدايا المتاحة'),
              if (_gifts.isEmpty)
                const Padding(padding: EdgeInsets.all(20), child: Text('لا توجد هدايا حالياً'))
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _gifts.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3, childAspectRatio: .92, crossAxisSpacing: 8, mainAxisSpacing: 8,
                    ),
                    itemBuilder: (context, index) {
                      final gift = _gifts[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(gift['emoji']?.toString() ?? '🎁', style: const TextStyle(fontSize: 28)),
                            const SizedBox(height: 5),
                            Text(gift['name']?.toString() ?? 'هدية', maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text('💎 \${gift['gem_cost']}', style: const TextStyle(color: _gemAccent, fontWeight: FontWeight.bold)),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
              _section('طلبات الشحن'),
              if (_topups.isEmpty)
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('ما عندك طلبات شحن بعد'))
              else
                ..._topups.map((item) => ListTile(
                  leading: const Icon(Icons.receipt_long_outlined, color: _gemAccent),
                  title: Text('\${item['gems_requested']} 💎 عبر \${_providerName(item['provider'].toString())}'),
                  subtitle: Text('\${item['amount_minor']} د.ع • \${_statusName(item['status'].toString())}'),
                )),
              _section('سجل الحركة'),
              if (_transactions.isEmpty)
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('ماكو حركات مسجلة بعد'))
              else
                ..._transactions.map((item) {
                  final amount = (item['amount'] as num).toInt();
                  return ListTile(
                    leading: Icon(amount >= 0 ? Icons.add_circle_outline : Icons.remove_circle_outline,
                      color: amount >= 0 ? Colors.green : Colors.redAccent),
                    title: Text(item['description']?.toString() ?? item['transaction_type'].toString()),
                    trailing: Text('\${amount > 0 ? '+' : ''}$amount 💎',
                      style: TextStyle(color: amount >= 0 ? Colors.green : Colors.redAccent, fontWeight: FontWeight.bold)),
                  );
                }),
            ],
          ),
        );
      },
    ),
  );
}
