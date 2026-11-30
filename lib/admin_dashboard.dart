import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _adminAccent = Color(0xFF9B6DFF);

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({
    super.key,
    required this.onReviewPosts,
    required this.onReviewTopups,
  });
  final VoidCallback onReviewPosts;
  final VoidCallback onReviewTopups;

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late Future<bool> _admin;
  late Future<Map<String, int>> _counts;

  @override
  void initState() {
    super.initState();
    _admin = _checkAdmin();
    _counts = _loadCounts();
  }

  Future<bool> _checkAdmin() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return false;
    final row = await Supabase.instance.client
        .from('app_admins').select('user_id').eq('user_id', uid).maybeSingle();
    return row != null;
  }

  Future<Map<String, int>> _loadCounts() async {
    final client = Supabase.instance.client;
    final values = await Future.wait([
      client.from('verification_requests').select('id').eq('status', 'pending'),
      client.from('content_reports').select('id').eq('status', 'pending'),
      client.from('profile_reports').select('id').eq('status', 'pending'),
      client.from('story_reports').select('id').eq('status', 'pending'),
      client.from('posts').select('id').eq('moderation_status', 'pending'),
      client.from('gem_topup_requests').select('id').eq('status', 'pending'),
    ]);
    return {
      'verification': values[0].length,
      'contentReports': values[1].length,
      'profileReports': values[2].length,
      'storyReports': values[3].length,
      'posts': values[4].length,
      'topups': values[5].length,
    };
  }

  void _refresh() {
    setState(() {
      _admin = _checkAdmin();
      _counts = _loadCounts();
    });
  }

  Widget _metric(String label, int value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Icon(icon, color: _adminAccent, size: 27),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
        Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
      ]),
    ),
  );

  Widget _action(String title, String subtitle, IconData icon, VoidCallback onTap) =>
      Card(child: ListTile(
        leading: Icon(icon, color: _adminAccent, size: 27),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_left),
        onTap: onTap,
      ));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('لوحة إدارة VEDORO'),
      actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<bool>(
      future: _admin,
      builder: (context, access) {
        if (access.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (access.data != true) {
          return const Center(child: Text('غير مصرح لك بالدخول إلى لوحة الإدارة.'));
        }
        return FutureBuilder<Map<String, int>>(
          future: _counts,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('تعذر تحميل إحصائيات الإدارة: ${snapshot.error}'),
              ));
            }
            final c = snapshot.data ?? <String, int>{};
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('نظرة عامة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator(),
                _metric('طلبات التوثيق المعلّقة', c['verification'] ?? 0, Icons.verified_user_outlined),
                _metric('بلاغات المنشورات', c['contentReports'] ?? 0, Icons.flag_outlined),
                _metric('بلاغات الحسابات', c['profileReports'] ?? 0, Icons.person_off_outlined),
                _metric('بلاغات القصص', c['storyReports'] ?? 0, Icons.auto_awesome_outlined),
                _metric('منشورات بانتظار المراجعة', c['posts'] ?? 0, Icons.video_library_outlined),
                _metric('طلبات شحن الجواهر', c['topups'] ?? 0, Icons.diamond_outlined),
                const SizedBox(height: 18),
                const Text('أدوات الإدارة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                _action('مراجعة طلبات التوثيق', 'قبول أو رفض طلبات علامة التوثيق', Icons.verified_outlined,
                  () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminVerificationQueuePage())); _refresh(); }),
                _action('مراجعة البلاغات', 'بلاغات الفيديوهات والحسابات وإغلاقها', Icons.policy_outlined,
                  () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminReportsPage())); _refresh(); }),
                _action('مراجعة المنشورات', 'اعتماد الفيديوهات أو رفضها', Icons.video_settings_outlined, widget.onReviewPosts),
                _action('طلبات شحن الجواهر', 'مراجعة إثباتات الدفع', Icons.diamond_outlined, widget.onReviewTopups),
              ],
            );
          },
        );
      },
    ),
  );
}

class AdminVerificationQueuePage extends StatefulWidget {
  const AdminVerificationQueuePage({super.key});
  @override
  State<AdminVerificationQueuePage> createState() => _AdminVerificationQueuePageState();
}

class _AdminVerificationQueuePageState extends State<AdminVerificationQueuePage> {
  late Future<List<Map<String, dynamic>>> _requests;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _requests = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client.from('verification_requests')
        .select('id,user_id,follower_count,created_at,status')
        .eq('status', 'pending').order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _review(Map<String, dynamic> item, bool approved) async {
    final id = item['id'].toString();
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await Supabase.instance.client.rpc('admin_review_verification', params: {
        'p_request_id': id,
        'p_approved': approved,
        'p_note': null,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(approved ? 'تم توثيق الحساب بنجاح.' : 'تم رفض طلب التوثيق.'),
      ));
      setState(() => _requests = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذرت مراجعة الطلب: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('طلبات التوثيق')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _requests,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الطلبات: ${snapshot.error}'));
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const Center(child: Text('لا توجد طلبات توثيق معلّقة.'));
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final item = rows[i];
            final id = item['id'].toString();
            return Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('معرّف الحساب: ${item['user_id']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('المتابعون وقت التقديم: ${item['follower_count']}'),
                Text('تاريخ الطلب: ${item['created_at']}'),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: FilledButton(
                    onPressed: _busy.contains(id) ? null : () => _review(item, true),
                    child: const Text('قبول وتوثيق'),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(
                    onPressed: _busy.contains(id) ? null : () => _review(item, false),
                    child: const Text('رفض'),
                  )),
                ]),
              ]),
            ));
          },
        );
      },
    ),
  );
}

class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});
  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  @override
  void initState() { super.initState(); _tabs = TabController(length: 3, vsync: this); }
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<List<Map<String, dynamic>>> _load(String table) async {
    final rows = await Supabase.instance.client.from(table).select()
        .eq('status', 'pending').order('created_at', ascending: false).limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _resolve(String table, Map<String, dynamic> item) async {
    final id = item['id'];
    try {
      await Supabase.instance.client.from(table).update({
        'status': 'reviewed',
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
        'reviewed_by': Supabase.instance.client.auth.currentUser!.id,
      }).eq('id', id);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث البلاغ: $e')));
    }
  }

  Widget _reportList(String table, String targetKey) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _load(table),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return Center(child: Padding(
        padding: const EdgeInsets.all(20), child: Text('تعذر تحميل البلاغات: ${snapshot.error}'),
      ));
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) return const Center(child: Text('لا توجد بلاغات معلّقة.'));
      return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: rows.length,
        itemBuilder: (context, i) {
          final item = rows[i];
          return Card(child: ListTile(
            title: Text((item['reason'] ?? 'بلاغ بدون سبب').toString()),
            subtitle: Text('المعرّف: ${item[targetKey] ?? 'غير متوفر'}\nالمبلّغ: ${item['reporter_id'] ?? '—'}'),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: 'إغلاق البلاغ',
              onPressed: () => _resolve(table, item),
              icon: const Icon(Icons.check_circle_outline, color: Colors.green),
            ),
          ));
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('مراجعة البلاغات'),
      bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'المنشورات'), Tab(text: 'الحسابات'), Tab(text: 'القصص')]),
    ),
    body: TabBarView(controller: _tabs, children: [
      _reportList('content_reports', 'post_id'),
      _reportList('profile_reports', 'reported_user_id'),
      _reportList('story_reports', 'story_id'),
    ]),
  );
}
