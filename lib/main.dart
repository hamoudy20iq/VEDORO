import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:filmkit/filmkit.dart' as filmkit;
import 'package:gal/gal.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'call_page.dart';
import 'auth_gate.dart';
import 'app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

final ValueNotifier<ThemeMode> appThemeMode = ValueNotifier(ThemeMode.dark);
final ValueNotifier<Locale> appLocale = ValueNotifier(const Locale('ar'));

final supportedAppLanguages = <Locale, String>{
  const Locale('ar'): 'العربية',
  const Locale('en'): 'English',
  const Locale('ku'): 'کوردی',
  const Locale('tr'): 'Türkçe',
  const Locale('fr'): 'Français',
  const Locale('es'): 'Español',
  const Locale('de'): 'Deutsch',
  const Locale('it'): 'Italiano',
  const Locale('pt'): 'Português',
  const Locale('ru'): 'Русский',
  const Locale('zh'): '中文',
  const Locale('ja'): '日本語',
  const Locale('ko'): '한국어',
  const Locale('hi'): 'हिन्दी',
  const Locale('ur'): 'اردو',
  const Locale('fa'): 'فارسی',
  const Locale('id'): 'Bahasa Indonesia',
  const Locale('ms'): 'Bahasa Melayu',
  const Locale('bn'): 'বাংলা',
  const Locale('pa'): 'ਪੰਜਾਬੀ',
  const Locale('nl'): 'Nederlands',
  const Locale('sv'): 'Svenska',
  const Locale('no'): 'Norsk',
  const Locale('da'): 'Dansk',
  const Locale('fi'): 'Suomi',
  const Locale('pl'): 'Polski',
  const Locale('uk'): 'Українська',
  const Locale('el'): 'Ελληνικά',
  const Locale('he'): 'עברית',
  const Locale('th'): 'ไทย',
  const Locale('vi'): 'Tiếng Việt',
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final savedTheme = preferences.getString('vedoro_theme') ?? 'dark';
  appThemeMode.value = savedTheme == 'light' ? ThemeMode.light : ThemeMode.dark;
  final savedLanguage = preferences.getString('vedoro_language') ?? 'ar';
  appLocale.value = supportedAppLanguages.keys.firstWhere(
    (locale) => locale.languageCode == savedLanguage,
    orElse: () => const Locale('ar'),
  );
  await Supabase.initialize(
    url: 'https://ybgclxavkdakegfpxgqh.supabase.co',
    publishableKey: 'sb_publishable_7zS8HOMf7qQaT0U_MYvcfw_IKA-lQIb',
  );
  runApp(const VedoroApp());
}

const accent = Color(0xFF9B6DFF);
const background = Color(0xFF08080D);

class PresenceLifecycle extends StatefulWidget {
  const PresenceLifecycle({super.key, required this.child});
  final Widget child;
  @override
  State<PresenceLifecycle> createState() => _PresenceLifecycleState();
}
class _PresenceLifecycleState extends State<PresenceLifecycle> with WidgetsBindingObserver {
  Timer? _heartbeat;
  StreamSubscription<AuthState>? _authSubscription;
  bool _active = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _active = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((_) => _syncPresence());
    _heartbeat = Timer.periodic(const Duration(minutes: 1), (_) => _syncPresence());
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPresence());
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    _syncPresence();
  }
  Future<void> _syncPresence() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      final settings = await client.from('profiles').select('show_activity_status, show_last_seen').eq('id', user.id).maybeSingle();
      final showActivity = settings?['show_activity_status'] != false;
      final showLastSeen = settings?['show_last_seen'] != false;
      final now = DateTime.now().toUtc().toIso8601String();
      await client.from('profiles').update({
        'is_online': _active && showActivity,
        if (showLastSeen || !_active) 'last_seen_at': now,
      }).eq('id', user.id);
    } catch (_) {
      // Presence is best-effort; connectivity loss must not interrupt the app.
    }
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _heartbeat?.cancel();
    _authSubscription?.cancel();
    _active = false;
    _syncPresence();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => widget.child;
}

class VedoroApp extends StatelessWidget {
  const VedoroApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: appThemeMode,
    builder: (context, mode, _) => ValueListenableBuilder<Locale>(
      valueListenable: appLocale,
      builder: (context, locale, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'VEDORO',
        locale: locale,
        supportedLocales: supportedAppLanguages.keys.toList(),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        localeResolutionCallback: (locale, supported) {
          return supported.firstWhere((item) => item.languageCode == locale?.languageCode,
            orElse: () => const Locale('ar'));
        },
        builder: (context, child) => PresenceLifecycle(
          child: Directionality(
            textDirection: appLocale.value.languageCode == 'ar' || appLocale.value.languageCode == 'ku'
                ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        themeMode: mode,
        theme: ThemeData(
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFF6F5FA),
          colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: background,
          colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
          useMaterial3: true,
        ),
        home: const AuthGate(),
      ),
    ),
  );
}

class DemoVideo {
  const DemoVideo({
    required this.url, required this.user, required this.caption,
    required this.music, required this.likes, this.status = 'approved',
    this.postId, this.authorId, this.likeCount = 0, this.commentCount = 0,
    this.isLiked = false, this.isFollowing = false, this.thumbnailUrl, this.audioSourcePostId, this.audioUrl,
  });
  final String url;
  final String user;
  final String caption;
  final String music;
  final String likes;
  final String status;
  final String? postId;
  final String? authorId;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final bool isFollowing;
  final String? thumbnailUrl;
  final String? audioSourcePostId;
  final String? audioUrl;
}

const demoVideos = [
  DemoVideo(
    url: 'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
    user: '@vedoro', caption: 'أهلاً بيكم بعالم VEDORO 💜 بداية مجتمعنا الجديد!',
    music: 'الصوت الأصلي - VEDORO', likes: '12.8K',
  ),
  DemoVideo(
    url: 'https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4',
    user: '@creator', caption: 'كل لحظة بيها قصة تستحق تنشاف ✨',
    music: 'موسيقى هادئة', likes: '8,420',
  ),
];

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int tab = 0;
  int activeVideo = 0;
  int feedRefresh = 0;
  int profileRefresh = 0;

  void openTab(int index) {
    if (index == 1) {
      _showCreateNotice();
      return;
    }
    // The profile already lives in the IndexedStack. Switching tabs keeps
    // navigation state consistent and avoids pushing a second profile route.
    setState(() => tab = index);
  }

  void _showCreateNotice() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      showDragHandle: true,
      builder: (sheetContext) => CreateVideoSheet(
        onUploaded: () {
          if (mounted) {
            setState(() {
              feedRefresh++;
              tab = 0;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم نشر الفيديو بنجاح على VEDORO 💜')),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      FeedScreen(key: ValueKey(feedRefresh), isActive: tab == 0, onPageChanged: (i) => activeVideo = i),
      const SizedBox.shrink(),
      const MessagesPage(),
      const NotificationsPage(),
      ProfilePage(key: ValueKey(profileRefresh)), 
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        height: 68,
        backgroundColor: Theme.of(context).colorScheme.surface,
        indicatorColor: accent.withValues(alpha: .18),
        selectedIndex: tab,
        onDestinationSelected: openTab,
        destinations: [
          NavigationDestination(icon: _AnimatedNavIcon(icon: Icons.home_outlined), selectedIcon: _AnimatedNavIcon(icon: Icons.home_rounded, selected: true), label: appTextForLanguage(appLocale.value.languageCode, 'home')),
          NavigationDestination(icon: _AnimatedNavIcon(icon: Icons.add_circle_outline_rounded), selectedIcon: _AnimatedNavIcon(icon: Icons.add_circle_rounded, selected: true), label: appTextForLanguage(appLocale.value.languageCode, 'create')),
          NavigationDestination(icon: _AnimatedNavIcon(icon: Icons.chat_bubble_outline_rounded), selectedIcon: _AnimatedNavIcon(icon: Icons.chat_bubble_rounded, selected: true), label: appTextForLanguage(appLocale.value.languageCode, 'messages')),
          NavigationDestination(
            icon: const NotificationBellIcon(),
            selectedIcon: const NotificationBellIcon(selected: true),
            label: appTextForLanguage(appLocale.value.languageCode, 'notifications'),
          ),
          NavigationDestination(icon: _AnimatedNavIcon(icon: Icons.person_outline_rounded), selectedIcon: _AnimatedNavIcon(icon: Icons.person_rounded, selected: true), label: appTextForLanguage(appLocale.value.languageCode, 'profile')),
        ],
      ),
    );
  }
}

class NotificationBellIcon extends StatelessWidget {
  const NotificationBellIcon({super.key, this.selected = false});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return Icon(selected ? Icons.notifications_active_rounded : Icons.notifications_none_rounded);
    final stream = Supabase.instance.client.from('notifications')
      .stream(primaryKey: ['id']).eq('recipient_id', uid);
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final unread = (snapshot.data ?? []).where((row) => row['is_read'] != true).length;
        return SizedBox(
          width: 42, height: 38,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            Icon(selected ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 25),
            if (unread > 0)
              Positioned(
                top: -2, right: -3,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE53945),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF111118), width: 1.5),
                  ),
                  child: Text(unread > 99 ? '99+' : '$unread',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                ),
              ),
          ]),
        );
      },
    );
  }
}

class CreateVideoSheet extends StatefulWidget {
  const CreateVideoSheet({super.key, required this.onUploaded, this.audioSourcePostId, this.audioLabel});
  final VoidCallback onUploaded;
  final String? audioSourcePostId;
  final String? audioLabel;
  @override
  State<CreateVideoSheet> createState() => _CreateVideoSheetState();
}

class _CreateVideoSheetState extends State<CreateVideoSheet> {
  final _picker = ImagePicker();
  final _caption = TextEditingController();
  XFile? _video;
  File? _editedVideo;
  VideoPlayerController? _preview;
  bool _busy = false;
  bool _editing = false;
  bool _savingDraft = false;
  String? _activeDraftId;
  String? _activeDraftPath;
  File get _uploadFile => _editedVideo ?? File(_video!.path);

  @override
  void dispose() { _caption.dispose(); _preview?.dispose(); super.dispose(); }

  void _error(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade700));
  }

  Future<void> _setPreview(String path) async {
    final old = _preview; _preview = null; await old?.dispose();
    final controller = VideoPlayerController.file(File(path));
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) { await controller.dispose(); return; }
      setState(() => _preview = controller);
    } catch (e) { await controller.dispose(); _error('تعذر معاينة الفيديو: $e'); }
  }

  Future<void> _pickVideo() async {
    try {
      final picked = await _picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 5));
      if (picked == null || !mounted) return;
      final file = File(picked.path);
      if (await file.length() > 100 * 1024 * 1024) { _error('حجم الفيديو أكبر من 100 ميغابايت.'); return; }
      final ext = picked.path.split('.').last.toLowerCase();
      if (!['mp4', 'mov', 'webm'].contains(ext)) { _error('الصيغة غير مدعومة. استخدم MP4 أو MOV أو WEBM.'); return; }
      setState(() { _video = picked; _editedVideo = null; });
      await _setPreview(picked.path);
    } catch (e) { _error('تعذر اختيار الفيديو: $e'); }
  }

  Future<void> _editVideo() async {
    if (_video == null || _editing || _busy) return;
    setState(() => _editing = true);
    try {
      final result = await filmkit.FilmkitEditor.open(context, path: _uploadFile.path);
      if (!mounted || result == null) return;
      final output = result.export;
      if (output == null || !await File(output.path).exists()) { _error('لم يتم تصدير الفيديو المعدّل.'); return; }
      setState(() => _editedVideo = File(output.path));
      await _setPreview(output.path);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تطبيق التعديلات وتجهيز الفيديو للنشر 💜')));
    } catch (e) { _error('تعذر فتح محرر الفيديو: $e'); }
    finally { if (mounted) setState(() => _editing = false); }
  }

  Future<void> _saveDraft() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _savingDraft || _busy) return;
    setState(() => _savingDraft = true);
    final client = Supabase.instance.client;
    String? uploadedPath;
    try {
      final draftId = _activeDraftId ?? DateTime.now().microsecondsSinceEpoch.toString();
      if (_video != null) {
        final ext = _uploadFile.path.split('.').last.toLowerCase();
        uploadedPath = '${user.id}/$draftId.$ext';
        await client.storage.from('vedoro-drafts').upload(uploadedPath!, _uploadFile,
          fileOptions: FileOptions(contentType: ext == 'mov' ? 'video/quicktime' : 'video/mp4', upsert: true));
      }
      final values = <String, dynamic>{
        if (_activeDraftId != null) 'id': _activeDraftId,
        'user_id': user.id, 'caption': _caption.text.trim(), 'media_type': 'video',
        'media_path': uploadedPath ?? _activeDraftPath,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      final row = await client.from('post_drafts').upsert(values).select('id').single();
      _activeDraftId = row['id'].toString();
      _activeDraftPath = uploadedPath ?? _activeDraftPath;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ المسودة بأمان 💜')));
    } catch (e) {
      if (uploadedPath != null) { try { await client.storage.from('vedoro-drafts').remove([uploadedPath]); } catch (_) {} }
      _error('تعذر حفظ المسودة: $e');
    } finally { if (mounted) setState(() => _savingDraft = false); }
  }

  Future<void> _openDrafts() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      final rows = await client.from('post_drafts').select('id, caption, media_path, updated_at')
        .eq('user_id', user.id).order('updated_at', ascending: false).limit(30);
      if (!mounted) return;
      final selected = await showModalBottomSheet<Map<String, dynamic>>(
        context: context, showDragHandle: true, isScrollControlled: true,
        builder: (ctx) => SafeArea(child: SizedBox(height: 420, child: Column(children: [
          const ListTile(title: Text('مسوداتي', style: TextStyle(fontWeight: FontWeight.bold))),
          Expanded(child: rows.isEmpty ? const Center(child: Text('ما عندك مسودات بعد')) : ListView(children: rows.map((row) => ListTile(
            leading: const Icon(Icons.video_library_outlined, color: accent),
            title: Text((row['caption'] ?? '').toString().isEmpty ? 'مسودة فيديو' : row['caption'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(row['updated_at'].toString().substring(0, 10)),
            onTap: () => Navigator.pop(ctx, Map<String, dynamic>.from(row)),
          )).toList())),
        ]))),
      );
      if (selected == null || !mounted) return;
      final path = selected['media_path']?.toString();
      String? localPath;
      if (path != null && path.isNotEmpty) {
        final bytes = await client.storage.from('vedoro-drafts').download(path);
        localPath = '${Directory.systemTemp.path}/vedoro_draft_${selected['id']}.mp4';
        await File(localPath).writeAsBytes(bytes, flush: true);
      }
      _caption.text = (selected['caption'] ?? '').toString();
      _activeDraftId = selected['id'].toString();
      _activeDraftPath = path;
      if (localPath != null) {
        setState(() { _video = XFile(localPath!); _editedVideo = null; });
        await _setPreview(localPath);
      } else { setState(() { _video = null; _editedVideo = null; }); }
    } catch (e) { _error('تعذر فتح المسودات: $e'); }
  }

  Future<void> _upload() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (_video == null || user == null || _busy) return;
    setState(() => _busy = true);
    final storage = Supabase.instance.client.storage.from('vedoro-videos');
    final ext = _uploadFile.path.split('.').last.toLowerCase();
    final mime = ext == 'mov' ? 'video/quicktime' : 'video/mp4';
    final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
    var uploaded = false;
    try {
      await storage.upload(path, _uploadFile,
        fileOptions: FileOptions(contentType: mime, upsert: false));
      uploaded = true;
      await Supabase.instance.client.from('posts').insert({
        'author_id': user.id, 'post_type': 'video', 'caption': _caption.text.trim(),
        'media_path': path, 'visibility': 'public', 'moderation_status': 'approved',
        if (widget.audioSourcePostId != null) 'audio_source_post_id': widget.audioSourcePostId,
      });
      if (_activeDraftId != null) {
        try { await Supabase.instance.client.from('post_drafts').delete().eq('id', _activeDraftId!).eq('user_id', user.id); } catch (_) {}
        if (_activeDraftPath != null) { try { await Supabase.instance.client.storage.from('vedoro-drafts').remove([_activeDraftPath!]); } catch (_) {} }
      }
      if (!mounted) return;
      Navigator.pop(context); widget.onUploaded();
    } catch (e) {
      if (uploaded) { try { await storage.remove([path]); } catch (_) {} }
      _error('فشل رفع الفيديو: $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Widget _chip(IconData icon, String label, VoidCallback? action) => OutlinedButton.icon(
    onPressed: action, icon: Icon(icon, size: 18), label: Text(label),
    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = Supabase.instance.client.auth.currentUser?.id;
    final profile = uid == null ? Future<Map<String,dynamic>?>.value(null)
      : Supabase.instance.client.from('profiles').select('username,display_name').eq('id', uid).maybeSingle();
    return SizedBox(
      height: MediaQuery.of(context).size.height * .92,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('منشور جديد', style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.close_rounded),
            onPressed: _busy ? null : () => Navigator.pop(context)),
          actions: [
            TextButton(onPressed: _busy || _savingDraft ? null : _openDrafts, child: const Text('مسوداتي')),
            TextButton(
            onPressed: _video == null || _busy || _editing ? null : _upload,
            child: _busy ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)) : const Text('نشر'))],
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          FutureBuilder<Map<String,dynamic>?>(future: profile, builder: (context,snapshot) {
            final p = snapshot.data ?? {};
            return Row(children: [
              const CircleAvatar(radius:25, backgroundColor: Color(0x339B6DFF),
                child: Icon(Icons.person_rounded,color:accent)),
              const SizedBox(width:12),
              Expanded(child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text((p['display_name'] ?? p['username'] ?? 'حسابك').toString(),
                  style: const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
                const SizedBox(height:4),
                Text('عام • يمكن للجميع مشاهدة الفيديو',style:TextStyle(color:theme.hintColor,fontSize:12)),
              ])),
            ]);
          }),
          const SizedBox(height:14),
          TextField(controller:_caption,maxLength:500,minLines:2,maxLines:5,
            decoration:const InputDecoration(hintText:'بم تفكر؟ اكتب وصف الفيديو أو أضف #هاشتاغ...',border:InputBorder.none)),
          if (widget.audioLabel != null) Container(
            margin: const EdgeInsets.only(bottom:12), padding:const EdgeInsets.all(12),
            decoration:BoxDecoration(color:accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(14)),
            child:Row(children:[const Icon(Icons.music_note,color:accent),const SizedBox(width:8),
              Expanded(child:Text('الصوت المختار: ${widget.audioLabel}',maxLines:1,overflow:TextOverflow.ellipsis))])),
          if (_video == null)
            InkWell(onTap:_busy?null:_pickVideo,borderRadius:BorderRadius.circular(18),
              child:Container(height:230,decoration:BoxDecoration(
                color:theme.colorScheme.surfaceContainerHighest.withValues(alpha:.45),
                borderRadius:BorderRadius.circular(18),border:Border.all(color:theme.dividerColor)),
                child:const Column(mainAxisAlignment:MainAxisAlignment.center,children:[
                  Icon(Icons.video_library_outlined,size:52,color:accent),SizedBox(height:12),
                  Text('إضافة فيديو من الهاتف',style:TextStyle(fontSize:17,fontWeight:FontWeight.w600)),
                  SizedBox(height:6),Text('MP4 أو MOV • حتى 5 دقائق و100 ميغابايت',style:TextStyle(color:Colors.grey,fontSize:12)),
                ])))
          else ...[
            ClipRRect(borderRadius:BorderRadius.circular(18),child:Container(height:330,color:Colors.black,
              child:_preview?.value.isInitialized == true
                ? Center(child:AspectRatio(aspectRatio:_preview!.value.aspectRatio,child:VideoPlayer(_preview!)))
                : const Center(child:CircularProgressIndicator()))),
            const SizedBox(height:8),
            Row(children:[
              Expanded(child:Text(_editedVideo == null ? _video!.name : 'فيديو معدّل • ${_video!.name}',
                maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:theme.hintColor,fontSize:12))),
              TextButton(onPressed:_busy||_editing?null:_pickVideo,child:const Text('تغيير الفيديو')),
            ]),
            Wrap(spacing:8,runSpacing:6,children:[
              _chip(Icons.auto_awesome,'فلاتر وتأثيرات',_busy||_editing?null:_editVideo),
              _chip(Icons.content_cut,'قص وتعديل',_busy||_editing?null:_editVideo),
              _chip(Icons.crop,'الأبعاد والغلاف',_busy||_editing?null:_editVideo),
              if (_editedVideo != null) _chip(Icons.undo,'إلغاء التعديلات',_busy?null:() async {
                setState(()=>_editedVideo=null); await _setPreview(_video!.path);
              }),
            ]),
            if (_editing) const Padding(padding:EdgeInsets.all(12),child:Row(
              mainAxisAlignment:MainAxisAlignment.center,children:[
                SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)),
                SizedBox(width:8),Text('جارٍ فتح محرر الفيديو...'),
              ])),
          ],
          const SizedBox(height:14), const Divider(),
          Wrap(spacing:8,runSpacing:6,children:[
            _chip(Icons.video_library_outlined,'فيديو',_busy?null:_pickVideo),
            _chip(Icons.person_add_alt_1,'الإشارة للأشخاص',()=>_error('ميزة الإشارة قيد التطوير.')),
            _chip(Icons.location_on_outlined,'الموقع',()=>_error('إضافة الموقع قيد التطوير.')),
            _chip(Icons.music_note,'الأصوات',widget.audioSourcePostId == null
              ? ()=>_error('مكتبة الأصوات قيد التجهيز، ويمكن استخدام الصوت المرتبط بالفيديو عند اختياره من صفحة الصوت.')
              : null),
          ]),
          const SizedBox(height:18),
          OutlinedButton.icon(onPressed:_busy||_editing||_savingDraft?null:_saveDraft,
            icon:_savingDraft?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.bookmark_add_outlined),
            label:Text(_savingDraft?'جارٍ حفظ المسودة...':'حفظ كمسودة'),
            style:OutlinedButton.styleFrom(minimumSize:const Size.fromHeight(48))),
          const SizedBox(height:10),
          FilledButton.icon(onPressed:_video==null||_busy||_editing?null:_upload,
            icon:const Icon(Icons.publish_rounded),label:Text(_busy?'جارٍ الرفع...':'نشر الفيديو'),
            style:FilledButton.styleFrom(backgroundColor:accent,foregroundColor:Colors.white,
              minimumSize:const Size.fromHeight(52),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15)))),
          const SizedBox(height:8),
          Text('تُطبّق الفلاتر والقص والتعديلات على ملف الفيديو المُصدّر قبل رفعه.',
            textAlign:TextAlign.center,style:TextStyle(color:theme.hintColor,fontSize:12)),
        ]),
      ),
    );
  }
}

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key, required this.onPageChanged, required this.isActive});
  final ValueChanged<int> onPageChanged;
  final bool isActive;
  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with WidgetsBindingObserver {
  int current = 0;
  bool _appResumed = true;
  bool get _feedIsActive => widget.isActive && _appResumed;
  bool _followingOnly = false;
  late Future<List<DemoVideo>> _videos;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appResumed = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _videos = _loadVideos();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (_appResumed != resumed && mounted) setState(() => _appResumed = resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<List<DemoVideo>> _loadVideos({bool? followingOnly}) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return [];
    final rows = await client.from('posts')
        .select('id, author_id, caption, media_path, thumbnail_path, audio_source_post_id, moderation_status, created_at')
        .eq('visibility', 'public')
        .or('moderation_status.eq.approved,author_id.eq.${user.id}')
        .order('created_at', ascending: false)
        .limit(40);
    if (rows.isEmpty) return [];

    final blockRows = await client.from('user_blocks')
        .select('blocker_id, blocked_id')
        .or('blocker_id.eq.${user.id},blocked_id.eq.${user.id}');
    final blockedIds = <String>{};
    for (final block in blockRows) {
      final blocker = block['blocker_id'].toString();
      final blocked = block['blocked_id'].toString();
      blockedIds.add(blocker == user.id ? blocked : blocker);
    }
    var visibleRows = rows.where((row) => !blockedIds.contains(row['author_id'].toString())).toList();
    if (visibleRows.isEmpty) return [];
    final followRows = await client.from('follows')
        .select('followed_id').eq('follower_id', user.id);
    final followedUsers = followRows.map((x) => x['followed_id'] as String).toSet();
    if (followingOnly ?? _followingOnly) {
      visibleRows = visibleRows.where((row) => followedUsers.contains(row['author_id'].toString())).toList();
    }
    if (visibleRows.isEmpty) return [];

    final postIds = visibleRows.map((row) => row['id'] as String).toList();
    final authorIds = visibleRows.map((row) => row['author_id'] as String).toSet().toList();
    final profileRows = await client.from('profiles')
        .select('id, username')
        .inFilter('id', authorIds);
    final names = <String, String>{
      for (final profile in profileRows)
        profile['id'] as String: '@${profile['username'] ?? 'user'}',
    };

    final likeRows = await client.from('post_likes')
        .select('post_id, user_id').inFilter('post_id', postIds);
    final commentRows = await client.from('comments')
        .select('post_id').inFilter('post_id', postIds);
    final likeCounts = <String, int>{};
    final commentCounts = <String, int>{};
    final likedPosts = <String>{};
    for (final item in likeRows) {
      final id = item['post_id'] as String;
      likeCounts[id] = (likeCounts[id] ?? 0) + 1;
      if (item['user_id'] == user.id) likedPosts.add(id);
    }
    for (final item in commentRows) {
      final id = item['post_id'] as String;
      commentCounts[id] = (commentCounts[id] ?? 0) + 1;
    }

    final popularity = <String, int>{};
    for (final id in postIds) {
      popularity[id] = (likeCounts[id] ?? 0) * 3 + (commentCounts[id] ?? 0) * 2;
    }
    final now = DateTime.now().toUtc();
    visibleRows.sort((a, b) {
      double score(Map<String, dynamic> row) {
        final id = row['id'].toString();
        final author = row['author_id'].toString();
        final created = DateTime.tryParse(row['created_at']?.toString() ?? '')?.toUtc() ?? now;
        final ageHours = now.difference(created).inHours.clamp(0, 24 * 30);
        final freshness = (720 - ageHours) / 24;
        final followBoost = followedUsers.contains(author) ? 12.0 : 0.0;
        final ownBoost = author == user.id ? 2.0 : 0.0;
        return (popularity[id] ?? 0).toDouble() + freshness + followBoost + ownBoost;
      }
      return score(b).compareTo(score(a));
    });

    final audioSourceIds = visibleRows
        .map((row) => row['audio_source_post_id']?.toString())
        .whereType<String>().where((id) => id.isNotEmpty).toSet().toList();
    final audioSourceUrls = <String, String>{};
    if (audioSourceIds.isNotEmpty) {
      final sourceRows = await client.from('posts').select('id, media_path').inFilter('id', audioSourceIds);
      for (final source in sourceRows) {
        final sourceId = source['id'].toString();
        final sourcePath = source['media_path']?.toString() ?? '';
        if (sourcePath.isNotEmpty) {
          try { audioSourceUrls[sourceId] = await client.storage.from('vedoro-videos').createSignedUrl(sourcePath, 3600); } catch (_) {}
        }
      }
    }

    final result = <DemoVideo>[];
    for (final row in visibleRows) {
      final path = row['media_path'] as String?;
      if (path == null || path.isEmpty) continue;
      final postId = row['id'] as String;
      final authorId = row['author_id'] as String;
      try {
        final url = await client.storage.from('vedoro-videos').createSignedUrl(path, 3600);
        String? thumbnailUrl;
        final thumbPath = row['thumbnail_path']?.toString();
        if (thumbPath != null && thumbPath.isNotEmpty) {
          try { thumbnailUrl = await client.storage.from('vedoro-thumbnails').createSignedUrl(thumbPath, 3600); } catch (_) {}
        }
        result.add(DemoVideo(
          postId: postId,
          authorId: authorId,
          url: url,
          thumbnailUrl: thumbnailUrl,
          user: names[authorId] ?? '@vedoro',
          caption: (row['caption'] ?? '').toString(),
          music: row['audio_source_post_id'] == null ? 'الصوت الأصلي - ${names[authorId] ?? '@vedoro'}' : 'صوت مستخدم من VEDORO',
          audioSourcePostId: (row['audio_source_post_id'] ?? postId).toString(),
          audioUrl: row['audio_source_post_id'] == null ? null : audioSourceUrls[row['audio_source_post_id'].toString()],
          likes: '${likeCounts[postId] ?? 0}',
          likeCount: likeCounts[postId] ?? 0,
          commentCount: commentCounts[postId] ?? 0,
          isLiked: likedPosts.contains(postId),
          isFollowing: followedUsers.contains(authorId),
          status: (row['moderation_status'] ?? 'pending').toString(),
        ));
      } catch (_) {
        // Skip media that the current user is not allowed to read.
      }
    }
    return result;
  }

  Widget _feedModeTabs() => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: Colors.black.withValues(alpha: .38), borderRadius: BorderRadius.circular(24)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      _feedModeButton('لك', false),
      const SizedBox(width: 4),
      _feedModeButton('متابَعون', true),
    ]),
  );

  Widget _feedModeButton(String label, bool following) {
    final selected = _followingOnly == following;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: selected ? null : () {
        setState(() {
          _followingOnly = following;
          current = 0;
          _videos = _loadVideos(followingOnly: following);
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: TextStyle(
          color: selected ? Colors.white : Colors.white70,
          fontSize: 14, fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<DemoVideo>>(
    future: _videos,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator(color: accent));
      }
      if (snapshot.hasError) {
        return Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('تعذر تحميل الفيديوهات: ${snapshot.error}', textAlign: TextAlign.center),
        ));
      }
      final videos = snapshot.data ?? [];
      if (videos.isEmpty) {
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 12, 0),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                _feedModeTabs(),
                IconButton(tooltip: 'بحث واستكشاف', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExplorePage())), icon: const Icon(Icons.search_rounded, color: Colors.white, size: 25)),
              ]),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BoshnawPage())),
                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                label: const Text('BOS HNAW'),
              ),
            ]),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.video_library_outlined, size: 66, color: accent),
              const SizedBox(height: 14),
              Text(_followingOnly ? 'ماكو فيديوهات من الحسابات اللي تتابعها' : 'ماكو فيديوهات منشورة بعد',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('اسحب للأسفل للتحديث أو اكتشف حسابات جديدة.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => setState(() {
                  _followingOnly = false;
                  _videos = _loadVideos(followingOnly: false);
                }),
                icon: const Icon(Icons.explore_outlined),
                label: const Text('العودة إلى لك'),
              ),
            ]),
          ),
          const Spacer(),
        ]);
      }
      return RefreshIndicator(
        color: accent,
        backgroundColor: Theme.of(context).colorScheme.surface,
        displacement: 72,
        onRefresh: () async {
          final fresh = _loadVideos();
          setState(() => _videos = fresh);
          await fresh;
        },
        child: Stack(children: [
          PageView.builder(
            scrollDirection: Axis.vertical,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            allowImplicitScrolling: true,
            itemCount: videos.length,
            onPageChanged: (index) {
              setState(() => current = index);
              widget.onPageChanged(index);
            },
            itemBuilder: (context, index) => RepaintBoundary(child: VideoFeedItem(
              key: ValueKey(videos[index].url), video: videos[index], active: _feedIsActive && current == index,
              onVideoUploaded: () { if (mounted) setState(() => _videos = _loadVideos()); },
            )),
          ),
          SafeArea(child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 12, 0),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                _feedModeTabs(),
                IconButton(tooltip: 'بحث واستكشاف', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExplorePage())), icon: const Icon(Icons.search_rounded, color: Colors.white, size: 25)),
              ]),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BoshnawPage())),
                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                label: const Text('BOS HNAW'),
                style: FilledButton.styleFrom(backgroundColor: accent.withValues(alpha: .22), foregroundColor: Colors.white),
              ),
            ]),
          )),
        ]),
      );
    },
  );
}


class BoshnawPage extends StatefulWidget {
  const BoshnawPage({super.key});
  @override
  State<BoshnawPage> createState() => _BoshnawPageState();
}

class _BoshnawPageState extends State<BoshnawPage> {
  Future<List<Map<String, dynamic>>>? _photos;
  bool _busy = false;

  @override
  void initState() { super.initState(); _photos = _loadPhotos(); }

  Future<List<Map<String, dynamic>>> _loadPhotos() async {
    final client = Supabase.instance.client;
    final rows = await client.from('boshnaw_photos')
      .select('id,user_id,media_path,overlay_text,created_at,expires_at')
      .gt('expires_at', DateTime.now().toUtc().toIso8601String())
      .order('created_at', ascending: false).limit(100);
    final result = List<Map<String, dynamic>>.from(rows);
    final ids = result.map((e) => e['user_id'].toString()).toSet().toList();
    if (ids.isNotEmpty) {
      final profiles = await client.from('profiles').select('id,username').inFilter('id', ids);
      final byId = {for (final p in profiles) p['id'].toString(): p};
      for (final row in result) { row['profile'] = byId[row['user_id'].toString()]; }
    }
    for (final row in result) {
      try {
        row['image_url'] = await client.storage.from('vedoro-boshnaw')
          .createSignedUrl(row['media_path'].toString(), 3600);
      } catch (_) { row['image_url'] = ''; }
    }
    return result;
  }

  Future<void> _capture(CameraDevice camera) async {
    if (_busy) return;
    try {
      final photo = await ImagePicker().pickImage(source: ImageSource.camera,
        preferredCameraDevice: camera, imageQuality: 88, maxWidth: 1800);
      if (photo == null || !mounted) return;
      final editor = TextEditingController();
      final overlay = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
        title: const Text('اكتب على صورة BOS HNAW'),
        content: TextField(controller: editor, maxLength: 100, maxLines: 3,
          decoration: const InputDecoration(hintText: 'كتابة على الصورة (اختياري)', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, editor.text.trim()), child: const Text('متابعة')),
        ],
      ));
      editor.dispose();
      if (overlay == null || !mounted) return;
      setState(() => _busy = true);
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) throw Exception('سجّل الدخول أولاً');
      final ext = photo.path.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      final path = user.id + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
      final storage = client.storage.from('vedoro-boshnaw');
      await storage.upload(path, File(photo.path),
        fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg', upsert: false));
      try {
        await client.from('boshnaw_photos').insert({
          'user_id': user.id, 'media_path': path, 'overlay_text': overlay,
          'expires_at': DateTime.now().toUtc().add(const Duration(hours: 24)).toIso8601String(),
        });
      } catch (_) {
        try { await storage.remove([path]); } catch (_) {}
        rethrow;
      }
      if (!mounted) return;
      setState(() => _photos = _loadPhotos());
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نشر صورة BOS HNAW لمدة 24 ساعة 💜')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر نشر الصورة: ' + e.toString())));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  String _url(String path) => Supabase.instance.client.storage.from('vedoro-boshnaw').getPublicUrl(path);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('BOS HNAW 📸')),
    body: Column(children: [
      Container(
        width: double.infinity, margin: const EdgeInsets.all(14), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6D3BD1), Color(0xFF292044)]), borderRadius: BorderRadius.circular(18)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('لحظتك هسه…', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(height: 4),
          Text('صوّر، اكتب عليها، وانشرها — تختفي بعد 24 ساعة', style: TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [
        Expanded(child: FilledButton.icon(onPressed: _busy ? null : () => _capture(CameraDevice.front),
          icon: const Icon(Icons.camera_front_rounded), label: const Text('الكاميرا الأمامية'))),
        const SizedBox(width: 10),
        Expanded(child: FilledButton.tonalIcon(onPressed: _busy ? null : () => _capture(CameraDevice.rear),
          icon: const Icon(Icons.camera_rear_rounded), label: const Text('الكاميرا الخلفية'))),
      ])),
      if (_busy) const LinearProgressIndicator(color: accent),
      const SizedBox(height: 10),
      Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _photos,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
          if (snapshot.hasError) return Center(child: Text('تعذر تحميل الصور: ' + snapshot.error.toString()));
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Center(child: Text('ماكو صور فورية منشورة حالياً 📸'));
          return RefreshIndicator(
            color: accent,
            onRefresh: () async { final next = _loadPhotos(); setState(() => _photos = next); await next; },
            child: ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                final profile = row['profile'] as Map<String, dynamic>?;
                final username = profile?['username']?.toString() ?? 'user';
                final overlay = row['overlay_text']?.toString() ?? '';
                final own = row['user_id'] == Supabase.instance.client.auth.currentUser?.id;
                return Card(clipBehavior: Clip.antiAlias, margin: const EdgeInsets.only(bottom: 16), child: Column(children: [
                  ListTile(
                    leading: CircleAvatar(child: Text(username.isEmpty ? 'V' : username[0].toUpperCase())),
                    title: Text('@' + username),
                    subtitle: const Text('صورة فورية • تختفي بعد 24 ساعة'),
                    trailing: own ? IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                      try {
                        await Supabase.instance.client.from('boshnaw_photos').delete().eq('id', row['id']);
                        await Supabase.instance.client.storage.from('vedoro-boshnaw').remove([row['media_path'].toString()]);
                        if (mounted) setState(() => _photos = _loadPhotos());
                      } catch (e) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر الحذف: ' + e.toString())));
                      }
                    }) : null,
                  ),
                  GestureDetector(
                    onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(row['image_url'].toString())))),
                    child: AspectRatio(aspectRatio: 4 / 5, child: Stack(fit: StackFit.expand, children: [
                      Image.network(row['image_url'].toString(), fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined))),
                      if (overlay.isNotEmpty) Positioned(left: 16, right: 16, bottom: 26,
                        child: Text(overlay, textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: Colors.black, blurRadius: 8)]))),
                    ])),
                  ),
                ]));
              }),
          );
        },
      )),
    ]),
  );
}

class VideoFeedItem extends StatefulWidget {
  const VideoFeedItem({super.key, required this.video, required this.active, required this.onVideoUploaded});
  final DemoVideo video;
  final bool active;
  final VoidCallback onVideoUploaded;
  @override
  State<VideoFeedItem> createState() => _VideoFeedItemState();
}

class _VideoFeedItemState extends State<VideoFeedItem> {
  VideoPlayerController? controller;
  VideoPlayerController? _audioController;
  bool _syncingAudio = false;
  late bool liked;
  late bool following;
  bool followRequestSent = false;
  late int likeCount;
  late int commentCount;
  bool showControls = false;
  bool failed = false;
  bool muted = false;
  bool saved = false;
  bool savingBusy = false;
  final List<Map<String, dynamic>> comments = [];
  Map<String, dynamic>? _replyTo;
  bool commentsLoading = false;
  bool actionBusy = false;
  Timer? _viewTimer;
  String? _viewRecordId;
  int _watchedMs = 0;
  bool _savingView = false;
  double playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    liked = widget.video.isLiked;
    following = widget.video.isFollowing;
    _loadFollowRequestState();
    likeCount = widget.video.likeCount;
    commentCount = widget.video.commentCount;
    _loadSavedState();
    controller = VideoPlayerController.networkUrl(Uri.parse(widget.video.url))
      ..setLooping(true)
      ..initialize().then((_) async {
        if (!mounted) return;
        if (widget.video.audioUrl != null) await controller!.setVolume(0);
        controller!.addListener(_syncAudioPosition);
        setState(() {});
        if (widget.active) { controller!.play(); _startViewTracking(); }
      }).catchError((_) {
        if (mounted) setState(() => failed = true);
      });
    final sourceAudioUrl = widget.video.audioUrl;
    if (sourceAudioUrl != null && sourceAudioUrl.isNotEmpty) {
      _audioController = VideoPlayerController.networkUrl(Uri.parse(sourceAudioUrl))
        ..setLooping(true)
        ..initialize().then((_) async {
          if (!mounted) return;
          await _audioController!.setVolume(muted ? 0 : 1);
          await _audioController!.setPlaybackSpeed(playbackSpeed);
          _audioController!.addListener(_syncAudioPosition);
          if (widget.active) await _audioController!.play();
        }).catchError((_) async {
          if (mounted) {
            _audioController?.dispose();
            _audioController = null;
            await controller?.setVolume(muted ? 0 : 1);
          }
        });
    }
  }

  @override
  void didUpdateWidget(covariant VideoFeedItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (!widget.active) {
      // Pause both tracks even if the visible video has not initialized yet.
      controller?.pause();
      _audioController?.pause();
      return;
    }
    if (controller?.value.isInitialized == true) {
      controller!.play();
      _startViewTracking();
    }
    if (_audioController?.value.isInitialized == true) {
      final position = controller?.value.position ?? Duration.zero;
      final duration = _audioController!.value.duration.inMilliseconds;
      final target = duration > 0 ? position.inMilliseconds % duration : 0;
      _audioController!.seekTo(Duration(milliseconds: target));
      _audioController!.play();
    }
  }

  @override
  void dispose() {
    _viewTimer?.cancel();
    _saveViewProgress();
    controller?.removeListener(_syncAudioPosition);
    _audioController?.removeListener(_syncAudioPosition);
    controller?.dispose();
    _audioController?.dispose();
    super.dispose();
  }

  Future<void> _seekVideoTo(double seconds) async {
    final target = Duration(milliseconds: (seconds * 1000).round());
    if (controller?.value.isInitialized != true) return;
    await controller!.seekTo(target);
    if (_audioController?.value.isInitialized == true) {
      final duration = _audioController!.value.duration.inMilliseconds;
      final audioTarget = duration > 0 ? target.inMilliseconds % duration : 0;
      await _audioController!.seekTo(Duration(milliseconds: audioTarget));
    }
  }

  String _formatVideoTime(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    final hours = totalSeconds ~/ 3600;
    if (hours > 0) return '$hours:$minutes:$seconds';
    return '$minutes:$seconds';
  }

  void _syncAudioPosition() {
    final video = controller;
    final audio = _audioController;
    if (!widget.active || _syncingAudio || video?.value.isPlaying != true || audio?.value.isInitialized != true) return;
    final audioDuration = audio!.value.duration.inMilliseconds;
    if (audioDuration <= 0) return;
    final targetMs = video!.value.position.inMilliseconds % audioDuration;
    final drift = (audio.value.position.inMilliseconds - targetMs).abs();
    if (drift > 500) {
      _syncingAudio = true;
      audio.seekTo(Duration(milliseconds: targetMs)).whenComplete(() => _syncingAudio = false);
    }
  }

  Future<void> _toggleMute() async {
    setState(() => muted = !muted);
    if (widget.video.audioUrl != null && _audioController?.value.isInitialized == true) {
      await _audioController!.setVolume(muted ? 0 : 1);
      await controller?.setVolume(0);
    } else if (controller?.value.isInitialized == true) {
      await controller!.setVolume(muted ? 0 : 1);
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(muted ? 'تم كتم الصوت' : 'تم تشغيل الصوت')));
  }

  Future<void> _openAudioDetails() async {
    final sourceId = widget.video.audioSourcePostId ?? widget.video.postId;
    if (sourceId == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تفاصيل هذا الصوت غير متاحة حالياً.')));
      return;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AudioDetailsPage(
      audioSourcePostId: sourceId,
      onUploaded: widget.onVideoUploaded,
    )));
  }

  void _startViewTracking() {
    if (_viewTimer != null || widget.video.postId == null) return;
    _viewTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !widget.active || controller?.value.isPlaying != true) return;
      _watchedMs += 5000;
      _saveViewProgress();
    });
  }

  Future<void> _saveViewProgress() async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null || _watchedMs <= 0 || _savingView) return;
    _savingView = true;
    try {
      final duration = controller?.value.duration.inMilliseconds ?? 0;
      final completed = duration > 0 && _watchedMs >= duration * 0.9;
      if (_viewRecordId == null) {
        final inserted = await Supabase.instance.client.from('post_views').insert({
          'post_id': postId,
          'viewer_id': user.id,
          'watch_duration_ms': _watchedMs,
          'video_duration_ms': duration > 0 ? duration : null,
          'completed': completed,
        }).select('id').single();
        _viewRecordId = inserted['id'].toString();
      } else {
        await Supabase.instance.client.from('post_views').update({
          'watch_duration_ms': _watchedMs,
          'video_duration_ms': duration > 0 ? duration : null,
          'completed': completed,
        }).eq('id', _viewRecordId!).eq('viewer_id', user.id);
      }
    } catch (_) {
      // A later timer tick or disposal retries the latest progress.
    } finally {
      _savingView = false;
    }
  }

  Future<void> _downloadVideo() async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('جارٍ تنزيل الفيديو إلى معرض الهاتف...')),
    );
    final client = HttpClient();
    File? tempFile;
    try {
      final uri = Uri.parse(widget.video.url);
      final response = await client.getUrl(uri).then((request) => request.close());
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('تعذر تحميل الفيديو (HTTP ${response.statusCode})');
      }
      final rawExtension = uri.pathSegments.isEmpty ? 'mp4' : uri.pathSegments.last.split('.').last.toLowerCase();
      final extension = ['mp4', 'mov', 'webm'].contains(rawExtension) ? rawExtension : 'mp4';
      final fileName = 'vedoro_${DateTime.now().microsecondsSinceEpoch}.$extension';
      tempFile = File('${Directory.systemTemp.path}/$fileName');
      await response.pipe(tempFile.openWrite());
      if (!await tempFile.exists() || await tempFile.length() == 0) {
        throw const FileSystemException('ملف الفيديو فارغ');
      }
      await Gal.putVideo(tempFile.path, album: 'VEDORO');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ الفيديو في معرض الهاتف ضمن ألبوم VEDORO 💜')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تنزيل الفيديو: $e'), backgroundColor: Colors.red.shade700),
        );
      }
    } finally {
      client.close(force: true);
      try { if (tempFile != null && await tempFile.exists()) await tempFile.delete(); } catch (_) {}
    }
  }

  Future<void> _showPlaybackSpeed() async {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final selected = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => SafeArea(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('سرعة تشغيل الفيديو', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          ...speeds.map((speed) => ListTile(
            title: Text('${speed}x', textAlign: TextAlign.center),
            trailing: playbackSpeed == speed ? const Icon(Icons.check, color: accent) : null,
            onTap: () => Navigator.pop(ctx, speed),
          )),
        ],
      )),
    );
    if (selected == null || !mounted || controller?.value.isInitialized != true) return;
    await controller!.setPlaybackSpeed(selected);
    if (_audioController?.value.isInitialized == true) await _audioController!.setPlaybackSpeed(selected);
    if (mounted) setState(() => playbackSpeed = selected);
  }

  void togglePlayback() {
    if (controller?.value.isInitialized != true) return;
    setState(() {
      if (controller!.value.isPlaying) {
        controller!.pause();
        _audioController?.pause();
      } else {
        if (_audioController?.value.isInitialized == true) {
          _audioController!.seekTo(controller!.value.position);
          _audioController!.play();
        }
        controller!.play();
      }
      showControls = true;
    });
  }

  Future<void> _loadSavedState() async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null) return;
    try {
      final row = await Supabase.instance.client.from('saved_posts')
        .select('post_id').eq('user_id', user.id).eq('post_id', postId).maybeSingle();
      if (mounted) setState(() => saved = row != null);
    } catch (_) {}
  }

  Future<void> _toggleSaved() async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null || savingBusy) return;
    final wasSaved = saved;
    setState(() { saved = !wasSaved; savingBusy = true; });
    try {
      if (wasSaved) {
        await Supabase.instance.client.from('saved_posts')
          .delete().eq('user_id', user.id).eq('post_id', postId);
      } else {
        await Supabase.instance.client.from('saved_posts')
          .insert({'user_id': user.id, 'post_id': postId});
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(wasSaved ? 'أزلنا الفيديو من المحفوظات' : 'انحفظ الفيديو بالمفضلة 💜')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => saved = wasSaved);
        _showActionError('تعذر حفظ الفيديو: $e');
      }
    } finally {
      if (mounted) setState(() => savingBusy = false);
    }
  }

  Future<void> _repostVideo() async {
    final user = Supabase.instance.client.auth.currentUser;
    final postId = widget.video.postId;
    if (user == null || postId == null) { _showActionError('تعذر إعادة نشر هذا الفيديو حالياً.'); return; }
    try {
      await Supabase.instance.client.from('post_reposts').insert({'user_id': user.id, 'post_id': postId});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت إعادة نشر الفيديو في ملفك الشخصي 💜')));
    } catch (e) {
      final message = e.toString().toLowerCase().contains('duplicate') ? 'سبق وأعدت نشر هذا الفيديو.' : 'تعذرت إعادة النشر: $e';
      _showActionError(message);
    }
  }

  Future<void> _copyVideoLink() async {
    await Clipboard.setData(ClipboardData(text: widget.video.url));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ رابط الفيديو')),
    );
  }

  Future<void> _addVideoToStory() async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null || actionBusy) return;
    setState(() => actionBusy = true);
    try {
      final client = Supabase.instance.client;
      final post = await client.from('posts').select('media_path')
        .eq('id', postId).maybeSingle();
      final sourcePath = post?['media_path']?.toString();
      if (sourcePath == null || sourcePath.isEmpty) {
        throw Exception('ملف الفيديو غير متاح');
      }
      final bytes = await client.storage.from('vedoro-videos').download(sourcePath);
      final storyPath = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.mp4';
      await client.storage.from('vedoro-stories').uploadBinary(
        storyPath, bytes,
        fileOptions: const FileOptions(contentType: 'video/mp4', upsert: false),
      );
      try {
        await client.from('stories').insert({
          'user_id': user.id,
          'media_path': storyPath,
          'media_type': 'video',
          'caption': widget.video.caption,
          'expires_at': DateTime.now().toUtc().add(const Duration(hours: 24)).toIso8601String(),
        });
      } catch (_) {
        try { await client.storage.from('vedoro-stories').remove([storyPath]); } catch (_) {}
        rethrow;
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تمت إضافة الفيديو إلى قصتك لمدة 24 ساعة 💜')),
      );
    } catch (e) {
      if (mounted) _showActionError('تعذرت إضافة الفيديو إلى القصة: $e');
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  Future<void> _shareVideoWithFriends() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      _showActionError('سجّل الدخول أولاً لمشاركة الفيديو.');
      return;
    }
    try {
      final following = await client.from('follows')
        .select('followed_id').eq('follower_id', user.id);
      final followers = await client.from('follows')
        .select('follower_id').eq('followed_id', user.id);
      final friendIds = <String>{
        ...following.map((x) => x['followed_id'].toString()),
        ...followers.map((x) => x['follower_id'].toString()),
      }..remove(user.id);
      if (friendIds.isEmpty) {
        _showActionError('ما عندك متابعين أو أشخاص تتابعهم لمشاركة الفيديو وياهم بعد.');
        return;
      }
      final profiles = await client.from('profiles')
        .select('id, username, avatar_path').inFilter('id', friendIds.toList())
        .order('username');
      if (!mounted) return;
      final selected = <String>{};
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        showDragHandle: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, refresh) => SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.of(sheetContext).viewInsets.bottom + 18),
              child: SizedBox(
                height: MediaQuery.of(sheetContext).size.height * .68,
                child: Column(
                  children: [
                    const Text('إرسال الفيديو إلى الأصدقاء', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text('اختَر شخصاً أو أكثر لمشاركة الفيديو معهم', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 12),
                    Expanded(child: ListView.builder(
                      itemCount: profiles.length,
                      itemBuilder: (ctx, index) {
                        final profile = profiles[index];
                        final id = profile['id'].toString();
                        final name = '@${profile['username'] ?? 'user'}';
                        final checked = selected.contains(id);
                        return ListTile(
                          leading: VedoroAvatar(path: profile['avatar_path']?.toString(), radius: 22),
                          title: Text(name),
                          trailing: Icon(checked ? Icons.check_circle : Icons.circle_outlined, color: checked ? accent : Colors.grey),
                          onTap: () => refresh(() { if (checked) { selected.remove(id); } else { selected.add(id); } }),
                        );
                      },
                    )),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: selected.isEmpty ? null : () async {
                          Navigator.pop(sheetContext);
                          try {
                            for (final recipientId in selected) {
                              final mine = await client.from('conversation_members')
                                .select('conversation_id').eq('user_id', user.id);
                              final myIds = mine.map((x) => x['conversation_id'].toString()).toList();
                              String? conversationId;
                              if (myIds.isNotEmpty) {
                                final theirs = await client.from('conversation_members')
                                  .select('conversation_id').eq('user_id', recipientId).inFilter('conversation_id', myIds);
                                for (final item in theirs) {
                                  final members = await client.from('conversation_members')
                                    .select('user_id').eq('conversation_id', item['conversation_id']);
                                  if (members.length == 2) { conversationId = item['conversation_id'].toString(); break; }
                                }
                              }
                              if (conversationId == null) {
                                final conversation = await client.from('conversations')
                                  .insert({'created_by': user.id, 'is_group': false})
                                  .select('id').single();
                                conversationId = conversation['id'].toString();
                                await client.from('conversation_members').insert([
                                  {'conversation_id': conversationId, 'user_id': user.id},
                                  {'conversation_id': conversationId, 'user_id': recipientId},
                                ]);
                              }
                              await client.from('messages').insert({
                                'conversation_id': conversationId,
                                'sender_id': user.id,
                                'body': '🎬 فيديو تمت مشاركته معك من VEDORO\n${widget.video.caption}\n${widget.video.url}',
                              });
                            }
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('تم إرسال الفيديو إلى ${selected.length} من الأصدقاء 💜')),
                            );
                          } catch (e) {
                            if (mounted) _showActionError('تعذر إرسال الفيديو: $e');
                          }
                        },
                        icon: const Icon(Icons.send_rounded),
                        label: Text('إرسال (${selected.length})'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) _showActionError('تعذر تحميل قائمة الأصدقاء: $e');
    }
  }

  void _showShareOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('خيارات الفيديو', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () { Navigator.pop(sheetContext); _shareVideoWithFriends(); },
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('إرسال إلى الأصدقاء'),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceAround,
                runAlignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(width: 88, child: _ShareOption(
                    icon: Icons.speed_rounded, label: 'سرعة التشغيل',
                    onTap: () { Navigator.pop(sheetContext); _showPlaybackSpeed(); },
                  )),
                  SizedBox(width: 88, child: _ShareOption(
                    icon: Icons.download_rounded, label: 'تنزيل الفيديو',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _downloadVideo();
                    },
                  )),
                  SizedBox(width: 88, child: _ShareOption(
                    icon: Icons.link_rounded, label: 'نسخ الرابط',
                    onTap: () { Navigator.pop(sheetContext); _copyVideoLink(); },
                  )),
                  SizedBox(width: 88, child: _ShareOption(
                    icon: Icons.add_photo_alternate_outlined, label: 'إضافة إلى القصة',
                    onTap: () { Navigator.pop(sheetContext); _addVideoToStory(); },
                  )),
                  SizedBox(width: 88, child: _ShareOption(
                    icon: Icons.repeat_rounded, label: 'إعادة نشر',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _repostVideo();
                    },
                  )),
                  SizedBox(width: 88, child: _ShareOption(
                    icon: Icons.campaign_outlined, label: 'ترويج',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showActionError('ميزة ترويج الفيديو قيد التجهيز.');
                    },
                  )),
                  SizedBox(width: 88, child: _ShareOption(
                    icon: Icons.flag_outlined, label: 'إبلاغ',
                    onTap: () { Navigator.pop(sheetContext); _reportPost(); },
                  )),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reportPost() async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null) return;
    final reasons = ['محتوى مسيء أو تنمّر', 'عنف أو محتوى خطير', 'محتوى جنسي', 'احتيال أو انتحال', 'حقوق ملكية', 'سبب آخر'];
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('الإبلاغ عن الفيديو', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        ...reasons.map((item) => ListTile(title: Text(item), onTap: () => Navigator.pop(ctx, item))),
      ])),
    );
    if (reason == null) return;
    try {
      await Supabase.instance.client.from('content_reports').insert({
        'reporter_id': user.id, 'post_id': postId, 'reason': reason,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('وصل بلاغك، شكراً لمساعدتنا في حماية المجتمع.')),
      );
    } catch (e) {
      if (mounted) _showActionError('تعذر إرسال البلاغ: $e');
    }
  }

  Future<void> _loadComments(StateSetter refreshSheet) async {
    final postId = widget.video.postId;
    if (postId == null) return;
    refreshSheet(() => commentsLoading = true);
    try {
      final client = Supabase.instance.client;
      final rows = await client.from('comments').select('id, body, author_id, parent_comment_id, created_at, media_path, media_type')
          .eq('post_id', postId).order('created_at', ascending: true).limit(100);
      final hiddenRows = await client.from('hidden_words').select('word').eq('user_id', client.auth.currentUser!.id);
      final hiddenWords = hiddenRows.map((x) => x['word'].toString().toLowerCase()).where((x) => x.isNotEmpty).toList();
      final visibleRows = rows.where((row) {
        final body = (row['body'] ?? '').toString().toLowerCase();
        return !hiddenWords.any((word) => body.contains(word));
      }).toList();
      final authorIds = visibleRows.map((row) => row['author_id'].toString()).toSet().toList();
      final commentIds = visibleRows.map((row) => row['id'].toString()).toList();
      final profiles = authorIds.isEmpty ? [] : await client.from('profiles')
          .select('id, username, avatar_path').inFilter('id', authorIds);
      final byId = {for (final p in profiles) p['id'].toString(): p};
      final likes = commentIds.isEmpty ? [] : await client.from('comment_likes').select('comment_id, user_id').inFilter('comment_id', commentIds);
      final counts = <String, int>{};
      final mine = <String>{};
      for (final like in likes) {
        final id = like['comment_id'].toString();
        counts[id] = (counts[id] ?? 0) + 1;
        if (like['user_id'] == client.auth.currentUser!.id) mine.add(id);
      }
      comments..clear()..addAll(visibleRows.map((row) {
        final id = row['id'].toString();
        return <String, dynamic>{...Map<String, dynamic>.from(row),
          'username': byId[row['author_id'].toString()]?['username'] ?? 'user',
          'avatar_path': byId[row['author_id'].toString()]?['avatar_path'],
          'like_count': counts[id] ?? 0, 'is_liked': mine.contains(id),
          'media_url': row['media_path'] == null ? null : client.storage.from('vedoro-comment-media').getPublicUrl(row['media_path'].toString())};
      }));
    } catch (e) {
      if (mounted) _showActionError('تعذر تحميل التعليقات: $e');
    } finally {
      refreshSheet(() => commentsLoading = false);
    }
  }

  static const _vedoroEmojiPack = ['😀','😂','🥹','😍','🥰','😘','😎','🤩','😭','🥺','😡','🤔','😴','🤗','🫶','❤️','💜','💙','💚','💛','🖤','🤍','🔥','✨','🎉','👏','🙏','💎','🌹','🦅','☕','🚀'];

  Future<void> _sendMediaComment(String mediaPath, String mediaType, StateSetter refreshSheet) async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null) return;
    try {
      await Supabase.instance.client.from('comments').insert({
        'post_id': postId, 'author_id': user.id,
        'body': mediaType == 'emoji' ? mediaPath : (mediaType == 'sticker' ? 'ملصق' : 'وسائط'),
        'media_path': mediaType == 'emoji' ? null : mediaPath,
        'media_type': mediaType,
        if (_replyTo != null) 'parent_comment_id': _replyTo!['id'],
      });
      _replyTo = null;
      await _loadComments(refreshSheet);
      if (mounted) setState(() => commentCount++);
      refreshSheet(() {});
    } catch (e) {
      if (mounted) _showActionError('تعذر إرسال التعليق: $e');
    }
  }

  Future<void> _pickCommentMedia(StateSetter refreshSheet, {bool gifOnly = false}) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final ext = picked.name.toLowerCase().split('.').last;
      final isGif = ext == 'gif';
      if (gifOnly && !isGif) {
        if (mounted) _showActionError('اختَر ملف GIF متحرك حتى ترسله كصورة متحركة.');
        return;
      }
      final mime = isGif ? 'image/gif' : (ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));
      final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.${isGif ? 'gif' : (ext == 'png' || ext == 'webp' ? ext : 'jpg')}';
      await Supabase.instance.client.storage.from('vedoro-comment-media').upload(
        path, File(picked.path), fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      await _sendMediaComment(path, isGif ? 'gif' : 'image', refreshSheet);
    } catch (e) {
      if (mounted) _showActionError('تعذر رفع الصورة: $e');
    }
  }

  Future<void> _showVedoroEmojiPicker(StateSetter refreshSheet) async {
    await showModalBottomSheet(
      context: context, backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('سمايلات VEDORO 💜', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: _vedoroEmojiPack.map((emoji) =>
            InkWell(onTap: () { Navigator.pop(ctx); _sendMediaComment(emoji, 'emoji', refreshSheet); },
              child: SizedBox(width: 42, height: 42, child: Center(child: Text(emoji, style: const TextStyle(fontSize: 28))))),
          ).toList()),
        ]),
      )),
    );
  }

  Future<void> _showMyStickers(StateSetter refreshSheet) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    Future<List<Map<String, dynamic>>> loadStickers() async {
      final rows = await Supabase.instance.client.from('user_stickers')
        .select('id, media_path').eq('user_id', user.id).order('created_at', ascending: false);
      return rows.map((x) => Map<String, dynamic>.from(x)).toList();
    }
    try {
      var stickers = await loadStickers();
      if (!mounted) return;
      await showModalBottomSheet(
        context: context, isScrollControlled: true,
        backgroundColor: Theme.of(context).colorScheme.surface, showDragHandle: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => SafeArea(
          child: SizedBox(height: MediaQuery.of(ctx).size.height * .55,
            child: Column(children: [
              const Text('ملصقاتي الخاصة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Padding(padding: const EdgeInsets.all(12), child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                    if (picked == null) return;
                    final ext = picked.name.toLowerCase().split('.').last;
                    final isGif = ext == 'gif';
                    final mime = isGif ? 'image/gif' : (ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));
                    final path = '${user.id}/stickers/${DateTime.now().microsecondsSinceEpoch}.${isGif ? 'gif' : (ext == 'png' || ext == 'webp' ? ext : 'jpg')}';
                    await Supabase.instance.client.storage.from('vedoro-comment-media').upload(path, File(picked.path), fileOptions: FileOptions(contentType: mime));
                    await Supabase.instance.client.from('user_stickers').insert({'user_id': user.id, 'media_path': path});
                    stickers = await loadStickers();
                    refresh(() {});
                  } catch (e) { if (mounted) _showActionError('تعذر إنشاء الملصق: $e'); }
                },
                icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('إنشاء ملصق من صوري'),
              )),
              Expanded(child: stickers.isEmpty
                ? const Center(child: Text('ما عندك ملصقات بعد، أنشئ أول ملصق من صورك'))
                : GridView.builder(padding: const EdgeInsets.all(12), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, crossAxisSpacing: 10, mainAxisSpacing: 10), itemCount: stickers.length, itemBuilder: (_, i) {
                    final path = stickers[i]['media_path'].toString();
                    final url = Supabase.instance.client.storage.from('vedoro-comment-media').getPublicUrl(path);
                    return InkWell(onTap: () { Navigator.pop(ctx); _sendMediaComment(path, 'sticker', refreshSheet); },
                      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(url, fit: BoxFit.cover)));
                  })),
            ]),
          ),
        )),
      );
    } catch (e) { if (mounted) _showActionError('تعذر تحميل ملصقاتك: $e'); }
  }

  Future<void> _sendComment(String value, StateSetter refreshSheet) async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null || value.trim().isEmpty) return;
    try {
      await Supabase.instance.client.from('comments').insert({
        'post_id': postId, 'author_id': user.id, 'body': value.trim(),
        if (_replyTo != null) 'parent_comment_id': _replyTo!['id'],
      });
      _replyTo = null;
      await _loadComments(refreshSheet);
      if (mounted) setState(() => commentCount++);
      refreshSheet(() {});
    } catch (e) {
      if (mounted) _showActionError('تعذر إرسال التعليق: $e');
    }
  }
  Future<void> _toggleCommentLike(Map<String, dynamic> comment, StateSetter refreshSheet) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    final id = comment['id'].toString();
    final wasLiked = comment['is_liked'] == true;
    refreshSheet(() { comment['is_liked'] = !wasLiked; comment['like_count'] = (comment['like_count'] as int? ?? 0) + (wasLiked ? -1 : 1); });
    try {
      if (wasLiked) { await client.from('comment_likes').delete().eq('comment_id', id).eq('user_id', uid); }
      else { await client.from('comment_likes').insert({'comment_id': id, 'user_id': uid}); }
    } catch (e) {
      refreshSheet(() { comment['is_liked'] = wasLiked; comment['like_count'] = (comment['like_count'] as int? ?? 0) + (wasLiked ? 1 : -1); });
      if (mounted) _showActionError('تعذر تسجيل الإعجاب: $e');
    }
  }

  void _showActionError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade700),
    );
  }

  Future<void> _toggleLike() async {
    final postId = widget.video.postId;
    final user = Supabase.instance.client.auth.currentUser;
    if (postId == null || user == null || actionBusy) return;
    final wasLiked = liked;
    setState(() {
      liked = !wasLiked;
      likeCount += wasLiked ? -1 : 1;
      actionBusy = true;
    });
    try {
      if (wasLiked) {
        await Supabase.instance.client.from('post_likes')
            .delete().eq('post_id', postId).eq('user_id', user.id);
      } else {
        await Supabase.instance.client.from('post_likes')
            .insert({'post_id': postId, 'user_id': user.id});
      }
    } catch (e) {
      if (mounted) {
        setState(() { liked = wasLiked; likeCount += wasLiked ? 1 : -1; });
        _showActionError('تعذر تحديث الإعجاب: $e');
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  Future<void> _loadFollowRequestState() async {
    final authorId = widget.video.authorId;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (authorId == null || uid == null || authorId == uid || following) return;
    try {
      final request = await Supabase.instance.client.from('follow_requests')
          .select('id').eq('requester_id', uid).eq('target_id', authorId)
          .eq('status', 'pending').maybeSingle();
      if (mounted) setState(() => followRequestSent = request != null);
    } catch (_) {}
  }

  Future<void> _toggleFollow() async {
    final authorId = widget.video.authorId;
    final user = Supabase.instance.client.auth.currentUser;
    if (authorId == null || user == null || authorId == user.id || actionBusy) return;
    final wasFollowing = following;
    final hadRequest = followRequestSent;
    setState(() => actionBusy = true);
    try {
      if (wasFollowing) {
        await Supabase.instance.client.from('follows')
            .delete().eq('follower_id', user.id).eq('followed_id', authorId);
        if (mounted) setState(() => following = false);
      } else {
        final profile = await Supabase.instance.client.from('profiles')
            .select('is_private').eq('id', authorId).maybeSingle();
        final isPrivate = profile?['is_private'] == true;
        if (isPrivate) {
          if (hadRequest) {
            await Supabase.instance.client.from('follow_requests').delete()
                .eq('requester_id', user.id).eq('target_id', authorId)
                .eq('status', 'pending');
            if (mounted) setState(() => followRequestSent = false);
          } else {
            await Supabase.instance.client.from('follow_requests').insert({
              'requester_id': user.id, 'target_id': authorId, 'status': 'pending',
            });
            if (mounted) setState(() => followRequestSent = true);
          }
        } else {
          await Supabase.instance.client.from('follows').upsert(
            {'follower_id': user.id, 'followed_id': authorId},
            onConflict: 'follower_id,followed_id',
            ignoreDuplicates: true,
          );
          final savedFollow = await Supabase.instance.client.from('follows')
              .select('follower_id')
              .eq('follower_id', user.id)
              .eq('followed_id', authorId)
              .maybeSingle();
          if (savedFollow == null) throw Exception('لم يتم حفظ المتابعة في قاعدة البيانات');
          if (mounted) setState(() => following = true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() { following = wasFollowing; followRequestSent = hadRequest; });
        _showActionError('تعذرت عملية المتابعة: $e');
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  void showComments() {
    final input = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, refreshSheet) {
          if (!commentsLoading && comments.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (sheetContext.mounted && !commentsLoading) _loadComments(refreshSheet);
            });
          }
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SizedBox(
              height: 430,
              child: Column(children: [
                const SizedBox(height: 18),
                Text('التعليقات $commentCount', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(color: Colors.white12),
                Expanded(child: commentsLoading
                  ? const Center(child: CircularProgressIndicator(color: accent))
                  : comments.isEmpty
                    ? const Center(child: Text('كن أول من يعلّق على هذا الفيديو', style: TextStyle(color: Colors.white54)))
                    : ListView.builder(itemCount: comments.length, itemBuilder: (_, i) {
                      final item = comments[i];
                      final reply = item['parent_comment_id'] != null;
                      return Padding(
                        padding: EdgeInsets.only(left: reply ? 32 : 0),
                        child: ListTile(
                          dense: true,
                          leading: VedoroAvatar(path: item['avatar_path']?.toString(), radius: 19),
                          title: Text('@${item['username']}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (reply) const Text('رد على تعليق', style: TextStyle(color: accent, fontSize: 10)),
                            if (item['media_type'] == 'emoji')
                              Text(item['body'].toString(), style: const TextStyle(fontSize: 30))
                            else if (item['media_url'] != null)
                              Padding(padding: const EdgeInsets.only(top: 5, bottom: 4),
                                child: ClipRRect(borderRadius: BorderRadius.circular(12),
                                  child: Image.network(item['media_url'].toString(), width: 150, height: 150, fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))))
                            else Text(item['body'].toString()),
                            Row(children: [
                              TextButton.icon(
                                onPressed: () {
                                  refreshSheet(() => _replyTo = item);
                                  input.text = '@${item['username']} ';
                                  input.selection = TextSelection.collapsed(offset: input.text.length);
                                },
                                icon: const Icon(Icons.reply, size: 16), label: const Text('رد'),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _toggleCommentLike(item, refreshSheet),
                                icon: Icon(item['is_liked'] == true ? Icons.favorite : Icons.favorite_border,
                                  color: item['is_liked'] == true ? accent : Colors.white60, size: 18),
                              ),
                              Text('${item['like_count']}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                            ]),
                          ]),
                        ),
                      );
                    })),
                if (_replyTo != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      Expanded(child: Text('الرد على @${_replyTo!['username']}', style: const TextStyle(color: accent, fontSize: 12))),
                      IconButton(onPressed: () => refreshSheet(() => _replyTo = null), icon: const Icon(Icons.close, size: 18)),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
                  child: Row(children: [
                    IconButton(tooltip: 'السمايلات', onPressed: () => _showVedoroEmojiPicker(refreshSheet), icon: const Icon(Icons.emoji_emotions_outlined, color: accent)),
                    IconButton(tooltip: 'صورة', onPressed: () => _pickCommentMedia(refreshSheet), icon: const Icon(Icons.image_outlined, color: accent)),
                    IconButton(tooltip: 'GIF', onPressed: () => _pickCommentMedia(refreshSheet, gifOnly: true), icon: const Icon(Icons.gif_box_outlined, color: accent)),
                    IconButton(tooltip: 'ملصقاتي', onPressed: () => _showMyStickers(refreshSheet), icon: const Icon(Icons.sticky_note_2_outlined, color: accent)),
                    Expanded(child: TextField(controller: input, textInputAction: TextInputAction.send, onSubmitted: (_) async {
                      final value = input.text.trim();
                      if (value.isNotEmpty) { input.clear(); await _sendComment(value, refreshSheet); }
                    }, decoration: InputDecoration(hintText: 'اكتب تعليقاً...', filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
                    IconButton(onPressed: () async {
                      final value = input.text.trim();
                      if (value.isNotEmpty) { input.clear(); await _sendComment(value, refreshSheet); }
                    }, icon: const Icon(Icons.send, color: accent)),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    ).whenComplete(input.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final ready = controller?.value.isInitialized == true;
    return GestureDetector(
      onTap: togglePlayback,
      onDoubleTap: () { if (!liked && !actionBusy) _toggleLike(); },
      child: Stack(fit: StackFit.expand, children: [
        Container(
          color: const Color(0xFF171323),
          child: ready
            ? FittedBox(fit: BoxFit.cover, child: SizedBox(width: controller!.value.size.width, height: controller!.value.size.height, child: VideoPlayer(controller!)))
            : (widget.video.thumbnailUrl != null
              ? Image.network(widget.video.thumbnailUrl!, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Center(child: failed
                    ? const Icon(Icons.play_circle_outline, size: 76, color: Colors.white54)
                    : const CircularProgressIndicator(color: accent)))
              : Center(child: failed
                  ? const Icon(Icons.play_circle_outline, size: 76, color: Colors.white54)
                  : const CircularProgressIndicator(color: accent))),
        ),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black54, Colors.transparent, Colors.transparent, Colors.black87], stops: [0, .2, .55, 1]))),
        if (showControls && ready && !controller!.value.isPlaying)
          const Center(child: Icon(Icons.play_arrow_rounded, size: 78, color: Colors.white)),
        Positioned(
          right: 8, bottom: 18,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            InkWell(
              onTap: widget.video.authorId == null ? null : () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => PublicProfilePage(userId: widget.video.authorId!),
              )),
              child: const CircleAvatar(radius: 20, backgroundColor: Colors.white24, child: Icon(Icons.person, size: 22, color: Colors.white)),
            ),
            const SizedBox(height: 10),
            _ActionButton(icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, label: '$likeCount', color: liked ? accent : Colors.white, onTap: _toggleLike),
            const SizedBox(height: 9),
            _ActionButton(icon: Icons.mode_comment_rounded, label: '$commentCount', onTap: showComments),
            const SizedBox(height: 9),
            _ActionButton(icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, label: saved ? 'محفوظ' : 'حفظ', color: saved ? accent : Colors.white, onTap: _toggleSaved),
            const SizedBox(height: 9),
            _ActionButton(icon: Icons.share_rounded, label: 'مشاركة', onTap: _showShareOptions),
            const SizedBox(height: 9),
            _ActionButton(icon: Icons.music_note_rounded, label: 'الصوت', onTap: _openAudioDetails, onLongPress: _toggleMute),
          ]),
        ),
        if (widget.video.status == 'pending')
          Positioned(
            top: 76, left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(18)),
              child: const Text('قيد المراجعة - ظاهر لك فقط', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ),
        Positioned(
          left: 16, right: 86, bottom: 28,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              GestureDetector(
                onTap: widget.video.authorId == null ? null : () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => PublicProfilePage(userId: widget.video.authorId!),
                )),
                child: Text(widget.video.user, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: actionBusy ? null : _toggleFollow,
                style: OutlinedButton.styleFrom(
                  foregroundColor: following || followRequestSent ? accent : Colors.white,
                  side: BorderSide(color: following || followRequestSent ? accent : Colors.white70),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 30),
                ),
                child: actionBusy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(following ? 'تتابعه' : (followRequestSent ? 'تم إرسال الطلب' : 'متابعة')), 
              ),
            ]),
            const SizedBox(height: 8),
            Text(widget.video.caption, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.music_note_rounded, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(child: GestureDetector(onTap: _openAudioDetails, child: Text(widget.video.music, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, decoration: TextDecoration.underline)))),
            ]),
          ]),
        ),
        if (ready)
          Positioned(
            left: 10, right: 10, bottom: 2,
            child: ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: controller!,
              builder: (context, value, _) {
                final totalMs = value.duration.inMilliseconds;
                final maxSeconds = totalMs > 0 ? totalMs / 1000 : 1.0;
                final currentSeconds = (value.position.inMilliseconds / 1000).clamp(0.0, maxSeconds).toDouble();
                return Container(
                  padding: const EdgeInsets.fromLTRB(9, 5, 9, 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .42),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
                        activeTrackColor: accent,
                        inactiveTrackColor: Colors.white38,
                        thumbColor: Colors.white,
                        overlayColor: accent.withValues(alpha: .2),
                      ),
                      child: Slider(
                        min: 0,
                        max: maxSeconds,
                        value: currentSeconds,
                        onChanged: totalMs <= 0 ? null : _seekVideoTo,
                      ),
                    ),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(_formatVideoTime(value.position), style: const TextStyle(color: Colors.white, fontSize: 10)),
                      Text(_formatVideoTime(value.duration), style: const TextStyle(color: Colors.white70, fontSize: 10)),
                    ]),
                  ]),
                );
              },
            ),
          ),
      ]),
    );
  }
}

class _ShareOption extends StatelessWidget {
  const _ShareOption({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          const SizedBox(height: 8),
          Text(label, textAlign: TextAlign.center,
            maxLines: 2, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    ),
  );
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap, this.onLongPress, this.color = Colors.white});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Color color;
  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => _pressed = true),
    onTapCancel: () => setState(() => _pressed = false),
    onTapUp: (_) => setState(() => _pressed = false),
    onTap: widget.onTap,
    onLongPress: widget.onLongPress,
    child: AnimatedScale(
      scale: _pressed ? .84 : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutBack,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: _pressed ? widget.color.withValues(alpha: .18) : Colors.transparent, shape: BoxShape.circle),
          child: Icon(widget.icon, size: 27, color: widget.color, shadows: const [Shadow(color: Colors.black54, blurRadius: 8)]),
        ),
        const SizedBox(height: 2),
        Text(widget.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.black, blurRadius: 5)])),
      ]),
    ),
  );
}

class _AnimatedNavIcon extends StatelessWidget {
  const _AnimatedNavIcon({required this.icon, this.selected = false});
  final IconData icon;
  final bool selected;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .82, end: selected ? 1.12 : 1),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutBack,
    builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
    child: Icon(icon, size: 25),
  );
}



class VedoroAvatar extends StatelessWidget {
  const VedoroAvatar({super.key, this.path, this.radius = 22});
  final String? path;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final value = path?.trim();
    final url = value == null || value.isEmpty ? null
      : Supabase.instance.client.storage.from('vedoro-avatars').getPublicUrl(value);
    return CircleAvatar(radius: radius, backgroundColor: accent,
      backgroundImage: url == null ? null : NetworkImage(url),
      child: url == null ? Icon(Icons.person, size: radius * 1.1, color: Colors.white) : null);
  }
}


class StoryTray extends StatefulWidget {
  const StoryTray({super.key});
  @override
  State<StoryTray> createState() => _StoryTrayState();
}

class _StoryTrayState extends State<StoryTray> {
  late Future<List<Map<String, dynamic>>> _stories;
  late Future<List<Map<String, dynamic>>> _notes;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _stories = _loadStories();
    _notes = _loadNotes();
  }

  Future<List<Map<String, dynamic>>> _loadNotes() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final following = await client.from('follows').select('followed_id').eq('follower_id', uid);
    final ids = <String>{uid, ...following.map((r) => r['followed_id'].toString())}.toList();
    final rows = await client.from('profiles')
      .select('id, username, avatar_path, note_text, note_audio_path, note_updated_at')
      .inFilter('id', ids);
    final cutoff = DateTime.now().toUtc().subtract(const Duration(hours: 24));
    return List<Map<String, dynamic>>.from(rows).where((p) {
      if (p['note_updated_at'] == null) return false;
      final updated = DateTime.tryParse(p['note_updated_at'].toString());
      return updated != null && updated.isAfter(cutoff) &&
        (((p['note_text'] ?? '').toString().isNotEmpty) || ((p['note_audio_path'] ?? '').toString().isNotEmpty));
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _loadStories() async {
    final client = Supabase.instance.client;
    final rows = await client.from('stories')
      .select('id, user_id, media_path, caption, created_at, expires_at')
      .gt('expires_at', DateTime.now().toUtc().toIso8601String())
      .order('created_at', ascending: false).limit(100);
    final stories = List<Map<String, dynamic>>.from(rows);
    final ids = stories.map((x) => x['user_id'].toString()).toSet().toList();
    if (ids.isNotEmpty) {
      final profiles = await client.from('profiles')
        .select('id, username, avatar_path').inFilter('id', ids);
      final byId = {for (final p in profiles) p['id'].toString(): p};
      for (final story in stories) {
        story['profile'] = byId[story['user_id'].toString()];
      }
    }
    return stories;
  }

  Future<void> _editTextNote() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final current = await client.from('profiles').select('note_text').eq('id', uid).maybeSingle();
    final controller = TextEditingController(text: current?['note_text']?.toString() ?? '');
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ملاحظة جديدة'),
        content: TextField(
          controller: controller, autofocus: true, maxLength: 80, maxLines: 3,
          decoration: const InputDecoration(hintText: 'بماذا تفكر؟', counterText: '80 حرف كحد أقصى'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    controller.dispose();
    if (text == null || !mounted) return;
    try {
      await client.from('profiles').update({
        'note_text': text.isEmpty ? null : text,
        'note_audio_path': null,
        'note_updated_at': text.isEmpty ? null : DateTime.now().toUtc().toIso8601String(),
      }).eq('id', uid);
      if (mounted) setState(() => _notes = _loadNotes());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ الملاحظة: $e')));
    }
  }

  Future<void> _recordVoiceNote() async {
    final recorder = AudioRecorder();
    final uid = Supabase.instance.client.auth.currentUser!.id;
    String? localPath;
    try {
      if (!await recorder.hasPermission()) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يجب السماح باستخدام المايكروفون')));
        return;
      }
      localPath = '${Directory.systemTemp.path}/vedoro_note_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100), path: localPath);
      final save = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('تسجيل ملاحظة صوتية'),
          content: const Row(children: [
            Icon(Icons.mic, color: Colors.redAccent),
            SizedBox(width: 10),
            Expanded(child: Text('التسجيل جارٍ... اضغط حفظ عند الانتهاء')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ التسجيل')),
          ],
        ),
      );
      final stopped = await recorder.stop();
      if (save != true || stopped == null || !mounted) return;
      final file = File(stopped);
      final path = '$uid/${DateTime.now().microsecondsSinceEpoch}.m4a';
      await Supabase.instance.client.storage.from('vedoro-notes').upload(
        path, file, fileOptions: const FileOptions(contentType: 'audio/mp4', upsert: false),
      );
      await Supabase.instance.client.from('profiles').update({
        'note_text': null,
        'note_audio_path': path,
        'note_updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', uid);
      if (mounted) {
        setState(() => _notes = _loadNotes());
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نشر ملاحظتك الصوتية 🎙️')));
      }
    } catch (e) {
      try { await recorder.cancel(); } catch (_) {}
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تسجيل الملاحظة: $e')));
    } finally {
      recorder.dispose();
      if (localPath != null) { try { final file = File(localPath); if (await file.exists()) await file.delete(); } catch (_) {} }
    }
  }

  Future<void> _showNote(Map<String, dynamic> note) async {
    final audioPath = note['note_audio_path']?.toString();
    if (audioPath != null && audioPath.isNotEmpty) {
      try {
        final url = await Supabase.instance.client.storage.from('vedoro-notes').createSignedUrl(audioPath, 900);
        if (!mounted) return;
        showModalBottomSheet(context: context, showDragHandle: true,
          builder: (_) => SafeArea(child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('@${note['username'] ?? 'user'}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              NoteAudioPlayer(url: url),
              const SizedBox(height: 10),
            ]),
          )));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تشغيل الصوت: $e')));
      }
    } else {
      if (!mounted) return;
      showDialog(context: context, builder: (_) => AlertDialog(
        title: Text('@${note['username'] ?? 'user'}'),
        content: Text(note['note_text']?.toString() ?? ''),
      ));
    }
  }

  Future<void> _manageCloseFriends() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    try {
      final follows = await client.from('follows').select('followed_id').eq('follower_id', uid);
      final ids = follows.map((r) => r['followed_id'].toString()).toList();
      if (ids.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تابع بعض الحسابات أولاً حتى تضيفها للأصدقاء المفضلين.')));
        return;
      }
      final profiles = await client.from('profiles').select('id, username, avatar_path').inFilter('id', ids);
      final existingRows = await client.from('story_close_friends').select('friend_id').eq('owner_id', uid);
      final selected = <String>{...existingRows.map((r) => r['friend_id'].toString())};
      if (!mounted) return;
      await showModalBottomSheet(
        context: context, isScrollControlled: true, showDragHandle: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => SafeArea(
          child: SizedBox(height: 520, child: Column(children: [
            const Padding(padding: EdgeInsets.all(12), child: Text('الأصدقاء المفضلون للقصة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('اختر الأشخاص الذين يمكنهم مشاهدة قصص الأصدقاء المفضلين.', textAlign: TextAlign.center)),
            Expanded(child: ListView(children: profiles.map((p) {
              final id = p['id'].toString();
              return CheckboxListTile(
                value: selected.contains(id), activeColor: accent,
                onChanged: (v) => refresh(() { if (v == true) { selected.add(id); } else { selected.remove(id); } }),
                secondary: VedoroAvatar(path: p['avatar_path']?.toString(), radius: 21),
                title: Text('@${p['username'] ?? 'user'}'),
              );
            }).toList())),
            Padding(padding: const EdgeInsets.all(12), child: FilledButton(
              onPressed: () async {
                try {
                  await client.from('story_close_friends').delete().eq('owner_id', uid);
                  if (selected.isNotEmpty) await client.from('story_close_friends').insert([
                    for (final id in selected) {'owner_id': uid, 'friend_id': id}
                  ]);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث الأصدقاء المفضلين 💚')));
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ القائمة: $e')));
                }
              },
              child: const Text('حفظ القائمة'),
            )),
          ])),
        )),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحميل الأصدقاء: $e')));
    }
  }

  Future<void> _createBoshnaw(CameraDevice camera) async {
    if (_uploading) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: camera,
        imageQuality: 90,
        maxWidth: 1800,
      );
      if (picked == null || !mounted) return;
      final file = File(picked.path);
      final size = await file.length();
      if (size > 10 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حجم الصورة يجب ألا يتجاوز 10 ميغابايت')));
        return;
      }
      final captionController = TextEditingController();
      final caption = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('اكتب على صورة BOS HNAW'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(file, height: 190, width: double.infinity, fit: BoxFit.cover)),
            const SizedBox(height: 12),
            TextField(controller: captionController, autofocus: true, maxLength: 120, maxLines: 2,
              decoration: const InputDecoration(hintText: 'اكتب نصاً يظهر فوق الصورة...')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, captionController.text.trim()), child: const Text('نشر الآن')),
          ],
        ),
      );
      captionController.dispose();
      if (caption == null || !mounted) return;
      setState(() => _uploading = true);
      final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.jpg';
      var uploaded = false;
      try {
        final client = Supabase.instance.client;
        await client.storage.from('vedoro-boshnaw').upload(
          path, file, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false),
        );
        uploaded = true;
        await client.from('boshnaw_posts').insert({
          'user_id': user.id,
          'media_path': path,
          'caption': caption.isEmpty ? null : caption,
          'expires_at': DateTime.now().toUtc().add(const Duration(hours: 24)).toIso8601String(),
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نُشرت صورة BOS HNAW لمدة 24 ساعة 📸')));
          await _openBoshnaw();
        }
      } catch (e) {
        if (uploaded) { try { await Supabase.instance.client.storage.from('vedoro-boshnaw').remove([path]); } catch (_) {} }
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر نشر الصورة: $e')));
      } finally {
        if (mounted) setState(() => _uploading = false);
      }
    } catch (e) {
      if (mounted) {
        final denied = e.toString().toLowerCase().contains('camera_access_denied') ||
          e.toString().toLowerCase().contains('did not allow camera access');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(denied
            ? 'إذن الكاميرا مرفوض. افتح إعدادات الهاتف > التطبيقات > VEDORO > الأذونات واسمح للكاميرا، ثم أعد المحاولة.'
            : 'تعذر فتح الكاميرا: $e'),
        ));
      }
    }
  }

  Future<void> _chooseBoshnawCamera() async {
    final camera = await showModalBottomSheet<CameraDevice>(
      context: context, showDragHandle: true,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(14), child: Text('التقط صورة فورية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        ListTile(leading: const Icon(Icons.camera_front_rounded, color: accent), title: const Text('الكاميرا الأمامية'), onTap: () => Navigator.pop(ctx, CameraDevice.front)),
        ListTile(leading: const Icon(Icons.camera_rear_rounded, color: accent), title: const Text('الكاميرا الخلفية'), onTap: () => Navigator.pop(ctx, CameraDevice.rear)),
      ])),
    );
    if (camera != null && mounted) await _createBoshnaw(camera);
  }

  Future<void> _openBoshnaw() async {
    try {
      final client = Supabase.instance.client;
      final rows = await client.from('boshnaw_posts')
        .select('id, user_id, media_path, caption, created_at, expires_at')
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false).limit(80);
      final items = List<Map<String, dynamic>>.from(rows);
      final ids = items.map((x) => x['user_id'].toString()).toSet().toList();
      if (ids.isNotEmpty) {
        final profiles = await client.from('profiles').select('id, username, avatar_path').inFilter('id', ids);
        final byId = {for (final p in profiles) p['id'].toString(): p};
        for (final item in items) { item['profile'] = byId[item['user_id'].toString()]; }
      }
      if (!mounted) return;
      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ماكو صور فورية منشورة حالياً. التقط أول صورة!')));
        await _chooseBoshnawCamera();
        return;
      }
      await Navigator.push(context, MaterialPageRoute(builder: (_) => BoshnawViewerPage(items: items)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحميل BOS HNAW: $e')));
    }
  }

  Future<void> _addStory() async {
    if (_uploading) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(12), child: Text('إنشاء قصة جديدة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        ListTile(leading: const Icon(Icons.image_outlined, color: accent), title: const Text('نشر صورة'), onTap: () => Navigator.pop(ctx, 'image')),
        ListTile(leading: const Icon(Icons.people_alt_outlined, color: Colors.green), title: const Text('صورة للأصدقاء المفضلين'), onTap: () => Navigator.pop(ctx, 'image_close')),
        ListTile(leading: const Icon(Icons.video_library_outlined, color: accent), title: const Text('نشر فيديو قصير'), onTap: () => Navigator.pop(ctx, 'video')),
        ListTile(leading: const Icon(Icons.people_alt_outlined, color: Colors.green), title: const Text('فيديو للأصدقاء المفضلين'), onTap: () => Navigator.pop(ctx, 'video_close')),
        const SizedBox(height: 8),
      ])),
    );
    if (choice == null || !mounted) return;
    var closeFriendsOnly = choice.endsWith('_close');
    if (!closeFriendsOnly) {
      try {
        final setting = await Supabase.instance.client.from('profiles')
          .select('story_default_audience').eq('id', user.id).maybeSingle();
        closeFriendsOnly = setting?['story_default_audience'] == 'close_friends';
      } catch (_) {}
    }
    final mediaChoice = choice.startsWith('image') ? 'image' : 'video';

    XFile? picked;
    try {
      if (mediaChoice == 'image') {
        picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1600);
      } else {
        picked = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 30));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر اختيار الملف: $e')));
      return;
    }
    if (picked == null || !mounted) return;
    final file = File(picked.path);
    final size = await file.length();
    if (size > 25 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حجم القصة يجب ألا يتجاوز 25 ميغابايت')));
      return;
    }
    final ext = picked.path.split('.').last.toLowerCase();
    final mime = mediaChoice == 'image'
      ? switch (ext) { 'png' => 'image/png', 'webp' => 'image/webp', 'jpg' || 'jpeg' => 'image/jpeg', _ => '' }
      : switch (ext) { 'mov' => 'video/quicktime', 'mp4' => 'video/mp4', _ => '' };
    if (mime.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الصيغ المدعومة: JPG/PNG/WEBP للصور وMP4/MOV للفيديو')));
      return;
    }
    final captionController = TextEditingController();
    final caption = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('أضف وصفاً للقصة (اختياري)'),
        content: TextField(controller: captionController, maxLength: 180, maxLines: 2, decoration: const InputDecoration(hintText: 'اكتب شيئاً...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, captionController.text.trim()), child: const Text('متابعة')),
        ],
      ),
    );
    captionController.dispose();
    if (caption == null || !mounted) return;

    setState(() => _uploading = true);
    final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
    var uploaded = false;
    try {
      final client = Supabase.instance.client;
      await client.storage.from('vedoro-stories').upload(
        path, file, fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      uploaded = true;
      await client.from('stories').insert({
        'user_id': user.id,
        'media_path': path,
        'media_type': choice,
        'caption': caption,
        'audience': closeFriendsOnly ? 'close_friends' : 'followers',
        'expires_at': DateTime.now().toUtc().add(const Duration(hours: 24)).toIso8601String(),
      });
      if (mounted) {
        setState(() => _stories = _loadStories());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mediaChoice == 'image' ? 'نُشرت صورتك كقصة لمدة 24 ساعة 💜' : 'نُشر فيديو القصة لمدة 24 ساعة 💜')),
        );
      }
    } catch (e) {
      if (uploaded) {
        try { await Supabase.instance.client.storage.from('vedoro-stories').remove([path]); } catch (_) {}
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر نشر القصة: $e')));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 190,
    child: FutureBuilder<List<Map<String, dynamic>>>(
      future: _stories,
      builder: (context, snapshot) {
        final all = snapshot.data ?? [];
        final grouped = <String, List<Map<String, dynamic>>>{};
        for (final story in all) {
          grouped.putIfAbsent(story['user_id'].toString(), () => []).add(story);
        }
        final users = grouped.entries.toList();
        final uid = Supabase.instance.client.auth.currentUser?.id;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: 70, child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _notes,
            builder: (context, notesSnapshot) {
              final notes = notesSnapshot.data ?? [];
              final uid = Supabase.instance.client.auth.currentUser?.id;
              return ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  SizedBox(width: 72, child: Column(children: [
                    GestureDetector(onTap: _editTextNote, child: Stack(alignment: Alignment.bottomRight, children: [
                      const VedoroAvatar(radius: 22),
                      Container(width: 18, height: 18, decoration: const BoxDecoration(color: accent, shape: BoxShape.circle),
                        child: const Icon(Icons.add, color: Colors.white, size: 13)),
                    ])),
                    const SizedBox(height: 3),
                    const Text('ملاحظتك', style: TextStyle(fontSize: 10)),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      GestureDetector(onTap: _editTextNote, child: const Icon(Icons.text_fields, size: 15, color: accent)),
                      const SizedBox(width: 7),
                      GestureDetector(onTap: _recordVoiceNote, child: const Icon(Icons.mic_none, size: 15, color: accent)),
                    ]),
                  ])),
                  ...notes.where((n) => n['id'].toString() != uid).map((note) => GestureDetector(
                    onTap: () => _showNote(note),
                    child: SizedBox(width: 76, child: Column(children: [
                      Container(width: 48, height: 48,
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: accent, width: 2)),
                        child: ClipOval(child: VedoroAvatar(path: note['avatar_path']?.toString(), radius: 23))),
                      const SizedBox(height: 3),
                      Text('@${note['username'] ?? 'user'}', style: const TextStyle(fontSize: 9), overflow: TextOverflow.ellipsis),
                      Icon(note['note_audio_path'] == null ? Icons.chat_bubble_outline : Icons.graphic_eq, size: 13, color: accent),
                    ])),
                  )),
                ],
              );
            },
          )),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              const Expanded(child: Text('القصص', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
              TextButton.icon(
                onPressed: _uploading ? null : _openBoshnaw,
                icon: const Icon(Icons.camera_alt_rounded, size: 17),
                label: const Text('BOS HNAW', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ),
              IconButton(onPressed: _manageCloseFriends, tooltip: 'الأصدقاء المفضلون', icon: const Icon(Icons.people_alt_outlined, color: Colors.green, size: 20)),
              IconButton(onPressed: _uploading ? null : _chooseBoshnawCamera, tooltip: 'التقاط صورة فورية', icon: const Icon(Icons.add_a_photo_outlined, color: accent, size: 20)),
            ]),
          ),
          Expanded(child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Builder(builder: (context) {
                final mine = grouped[uid] ?? [];
                return SizedBox(width: 72, child: Column(children: [
                  GestureDetector(
                    onTap: mine.isNotEmpty ? () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => StoryViewerPage(stories: mine),
                    )).then((_) { if (mounted) setState(() => _stories = _loadStories()); }) : null,
                    child: Stack(alignment: Alignment.bottomRight, children: [
                      const VedoroAvatar(radius: 25),
                      Container(width: 20, height: 20,
                        decoration: const BoxDecoration(color: accent, shape: BoxShape.circle),
                        child: const Icon(Icons.auto_stories, size: 13, color: Colors.white)),
                    ]),
                  ),
                  const SizedBox(height: 2),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(child: Text(mine.isEmpty ? 'قصتك' : 'قصتك', style: const TextStyle(fontSize: 10), overflow: TextOverflow.ellipsis)),
                    GestureDetector(onTap: _uploading ? null : _addStory,
                      child: const Icon(Icons.add_circle, size: 17, color: accent)),
                  ]),
                ]));
              }),
              ...users.where((entry) => entry.key != uid).map((entry) {
                final first = entry.value.first;
                final profile = first['profile'] as Map<String, dynamic>?;
                final username = (profile?['username'] ?? 'user').toString();
                return GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => StoryViewerPage(stories: entry.value),
                  )).then((_) { if (mounted) setState(() => _stories = _loadStories()); }),
                  child: SizedBox(width: 72, child: Column(children: [
                    Container(padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: accent, width: 2)),
                      child: VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 23)),
                    const SizedBox(height: 5),
                    Text(username, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
                  ])),
                );
              }),
            ],
          )),
        ]);
      },
    ),
  );
}

class BoshnawViewerPage extends StatelessWidget {
  const BoshnawViewerPage({super.key, required this.items});
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('BOS HNAW 📸')),
    body: PageView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final path = item['media_path'].toString();
        final caption = (item['caption'] ?? '').toString();
        final profile = item['profile'] as Map<String, dynamic>?;
        return FutureBuilder<String>(
          future: Supabase.instance.client.storage.from('vedoro-boshnaw').createSignedUrl(path, 900),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
            if (snapshot.hasError || !snapshot.hasData) return const Center(child: Text('تعذر عرض الصورة', style: TextStyle(color: Colors.white)));
            return Stack(fit: StackFit.expand, children: [
              InteractiveViewer(child: Image.network(snapshot.data!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.white54, size: 48)))),
              Positioned(left: 16, right: 16, top: 16, child: Row(children: [
                const CircleAvatar(radius: 17, child: Icon(Icons.person, size: 18)),
                const SizedBox(width: 9),
                Text('@${profile?['username'] ?? 'user'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.black, blurRadius: 8)])),
                const Spacer(),
                Text('24 ساعة', style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 12, shadows: const [Shadow(color: Colors.black, blurRadius: 8)])),
              ])),
              if (caption.isNotEmpty) Positioned(left: 20, right: 20, bottom: 36, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .38), borderRadius: BorderRadius.circular(14)),
                child: Text(caption, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
              )),
            ]);
          },
        );
      },
    ),
  );
}

class NoteAudioPlayer extends StatefulWidget {
  const NoteAudioPlayer({super.key, required this.url});
  final String url;
  @override
  State<NoteAudioPlayer> createState() => _NoteAudioPlayerState();
}
class _NoteAudioPlayerState extends State<NoteAudioPlayer> {
  late final AudioPlayer _player;
  bool _ready = false;
  bool _playing = false;
  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _player.setUrl(widget.url).then((_) { if (mounted) setState(() => _ready = true); }).catchError((_) {});
    _player.playerStateStream.listen((state) { if (mounted) setState(() => _playing = state.playing); });
  }
  @override
  void dispose() { _player.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Row(children: [
    IconButton(onPressed: !_ready ? null : () async {
      if (_playing) { await _player.pause(); } else {
        if (_player.processingState == ProcessingState.completed) await _player.seek(Duration.zero);
        await _player.play();
      }
    }, icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle, color: accent, size: 34)),
    const Expanded(child: Text('ملاحظة صوتية')),
    StreamBuilder<Duration?>(stream: _player.durationStream, builder: (context, d) =>
      StreamBuilder<Duration>(stream: _player.positionStream, builder: (context, p) {
        final total = d.data ?? Duration.zero;
        final pos = p.data ?? Duration.zero;
        return Text('${pos.inSeconds}s / ${total.inSeconds}s', style: const TextStyle(fontSize: 11));
      })),
  ]);
}

class StoryVideoPlayer extends StatefulWidget {
  const StoryVideoPlayer({super.key, required this.url});
  final String url;
  @override
  State<StoryVideoPlayer> createState() => _StoryVideoPlayerState();
}

class _StoryVideoPlayerState extends State<StoryVideoPlayer> {
  late final VideoPlayerController _controller;
  bool _ready = false;
  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (!mounted) return;
        _controller.setLooping(false);
        _controller.play();
        setState(() => _ready = true);
      }).catchError((_) {});
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator(color: accent));
    return Center(child: AspectRatio(
      aspectRatio: _controller.value.aspectRatio,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        VideoPlayer(_controller),
        VideoProgressIndicator(_controller, allowScrubbing: true, colors: const VideoProgressColors(playedColor: accent, bufferedColor: Colors.white38, backgroundColor: Colors.white24)),
        Align(alignment: Alignment.center, child: IconButton.filledTonal(
          onPressed: () => setState(() => _controller.value.isPlaying ? _controller.pause() : _controller.play()),
          icon: Icon(_controller.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
        )),
      ]),
    ));
  }
}

class StoryViewerPage extends StatefulWidget {
  const StoryViewerPage({super.key, required this.stories});
  final List<Map<String, dynamic>> stories;
  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage> {
  int _index = 0;
  late Future<String> _url;
  final _reply = TextEditingController();
  bool _reacting = false;
  bool _replying = false;
  static const _reactions = ['❤️','😂','😮','🔥','👏','😍'];

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _react(String emoji) async {
    if (_reacting) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => _reacting = true);
    try {
      await Supabase.instance.client.from('story_reactions').upsert({
        'story_id': widget.stories[_index]['id'],
        'user_id': user.id,
        'reaction': emoji,
      }, onConflict: 'story_id,user_id');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('أرسلت تفاعلك $emoji')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إرسال التفاعل: $e')),
      );
    } finally {
      if (mounted) setState(() => _reacting = false);
    }
  }

  Future<void> _replyToStory() async {
    final body = _reply.text.trim();
    if (body.isEmpty || _replying) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    final storyOwner = widget.stories[_index]['user_id'].toString();
    if (user == null || storyOwner == user.id) return;
    setState(() => _replying = true);
    try {
      final mine = await client.from('conversation_members')
        .select('conversation_id').eq('user_id', user.id);
      final myIds = mine.map((x) => x['conversation_id'].toString()).toList();
      String? conversationId;
      if (myIds.isNotEmpty) {
        final theirs = await client.from('conversation_members')
          .select('conversation_id').eq('user_id', storyOwner).inFilter('conversation_id', myIds);
        if (theirs.isNotEmpty) conversationId = theirs.first['conversation_id'].toString();
      }
      if (conversationId == null) {
        final conversation = await client.from('conversations')
          .insert({'created_by': user.id, 'is_group': false})
          .select('id').single();
        conversationId = conversation['id'].toString();
        await client.from('conversation_members').insert([
          {'conversation_id': conversationId, 'user_id': user.id},
          {'conversation_id': conversationId, 'user_id': storyOwner},
        ]);
      }
      await client.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': user.id,
        'body': 'رد على القصة: $body',
      });
      _reply.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال الرد إلى الرسائل الخاصة 💬')),
        );
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => ChatPage(conversationId: conversationId!, title: 'محادثة VEDORO'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إرسال الرد: $e')),
      );
    } finally {
      if (mounted) setState(() => _replying = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _setUrl();
    _recordView();
  }

  Future<void> _recordView() async {
    final user = Supabase.instance.client.auth.currentUser;
    final story = widget.stories[_index];
    if (user == null || story['user_id'].toString() == user.id) return;
    try {
      await Supabase.instance.client.from('story_views').upsert({
        'story_id': story['id'], 'viewer_id': user.id,
      }, onConflict: 'story_id,viewer_id', ignoreDuplicates: true);
    } catch (_) {}
  }

  Future<void> _reportStory() async {
    final user = Supabase.instance.client.auth.currentUser;
    final story = widget.stories[_index];
    if (user == null || story['user_id'].toString() == user.id) return;
    const reasons = ['محتوى مسيء أو تنمّر', 'عنف أو محتوى خطير', 'محتوى جنسي', 'احتيال أو انتحال', 'انتهاك الخصوصية', 'سبب آخر'];
    final reason = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const ListTile(title: Text('الإبلاغ عن القصة', style: TextStyle(fontWeight: FontWeight.bold))),
        ...reasons.map((item) => ListTile(title: Text(item), onTap: () => Navigator.pop(ctx, item))),
      ])),
    );
    if (reason == null || !mounted) return;
    try {
      await Supabase.instance.client.from('story_reports').insert({
        'reporter_id': user.id, 'story_id': story['id'], 'reason': reason,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('وصل بلاغك، شكراً لمساعدتنا في حماية VEDORO.')),
      );
    } catch (e) {
      final duplicate = e.toString().toLowerCase().contains('duplicate') || e.toString().contains('23505');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(duplicate ? 'سبق وأبلغت عن هذه القصة.' : 'تعذر إرسال البلاغ: $e'),
      ));
    }
  }

  Future<void> _showStoryInsights() async {
    final storyId = widget.stories[_index]['id'];
    try {
      final client = Supabase.instance.client;
      final views = await client.from('story_views')
        .select('viewer_id, viewed_at').eq('story_id', storyId)
        .order('viewed_at', ascending: false);
      final reactions = await client.from('story_reactions')
        .select('user_id, reaction, created_at').eq('story_id', storyId)
        .order('created_at', ascending: false);
      final ids = <String>{
        ...views.map((x) => x['viewer_id'].toString()),
        ...reactions.map((x) => x['user_id'].toString()),
      }.toList();
      final profiles = ids.isEmpty ? [] : await client.from('profiles')
        .select('id, username, avatar_path').inFilter('id', ids);
      final byId = {for (final p in profiles) p['id'].toString(): p};
      if (!mounted) return;
      showModalBottomSheet(
        context: context, backgroundColor: Theme.of(context).colorScheme.surface,
        isScrollControlled: true, showDragHandle: true,
        builder: (ctx) => SafeArea(child: SizedBox(height: 440, child: Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: Text(
            'مشاهدو القصة والتفاعلات • ${views.length} مشاهدة',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
          Expanded(child: ListView(children: [
            const ListTile(title: Text('المشاهدات', style: TextStyle(color: accent, fontWeight: FontWeight.bold))),
            if (views.isEmpty) const ListTile(title: Text('لا توجد مشاهدات بعد')),
            ...views.map((v) {
              final p = byId[v['viewer_id'].toString()];
              return ListTile(
                leading: VedoroAvatar(path: p?['avatar_path']?.toString(), radius: 20),
                title: Text('@${p?['username'] ?? 'user'}'),
                subtitle: const Text('شاهد القصة'),
              );
            }),
            const Divider(color: Colors.white12),
            const ListTile(title: Text('التفاعلات', style: TextStyle(color: accent, fontWeight: FontWeight.bold))),
            if (reactions.isEmpty) const ListTile(title: Text('لا توجد تفاعلات بعد')),
            ...reactions.map((r) {
              final p = byId[r['user_id'].toString()];
              return ListTile(
                leading: VedoroAvatar(path: p?['avatar_path']?.toString(), radius: 20),
                title: Text('@${p?['username'] ?? 'user'}'),
                trailing: Text(r['reaction'].toString(), style: const TextStyle(fontSize: 25)),
              );
            }),
          ])),
        ]))),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحميل إحصاءات القصة: $e')),
      );
    }
  }

  void _setUrl() {
    final path = widget.stories[_index]['media_path'].toString();
    _url = Supabase.instance.client.storage.from('vedoro-stories').createSignedUrl(path, 600);
  }

  void _next() {
    if (_index + 1 >= widget.stories.length) { Navigator.pop(context); return; }
    setState(() { _index++; _setUrl(); });
    _recordView();
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.stories[_index];
    final profile = story['profile'] as Map<String, dynamic>?;
    final isOwner = story['user_id'].toString() == Supabase.instance.client.auth.currentUser?.id;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Row(children: [
          VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 17),
          const SizedBox(width: 9),
          Text('@${profile?['username'] ?? 'user'}', style: const TextStyle(fontSize: 14)),
        ]),
        actions: isOwner ? null : [
          IconButton(
            tooltip: 'الإبلاغ عن القصة',
            onPressed: _reportStory,
            icon: const Icon(Icons.flag_outlined, color: Colors.white),
          ),
        ],
      ),
      body: FutureBuilder<String>(
        future: _url,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('تعذر تحميل القصة'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: accent));
          return Stack(fit: StackFit.expand, children: [
            GestureDetector(onTap: _next,
              child: story['media_type'] == 'video' ? StoryVideoPlayer(key: ValueKey(story['id']), url: snapshot.data!) : InteractiveViewer(child: Center(child: Image.network(snapshot.data!, fit: BoxFit.contain)))),
            Positioned(top: 12, left: 16, right: 16,
              child: LinearProgressIndicator(value: (_index + 1) / widget.stories.length,
                backgroundColor: Colors.white24, color: accent)),
            if ((story['caption'] ?? '').toString().isNotEmpty)
              Positioned(bottom: 112, left: 20, right: 20,
                child: IgnorePointer(child: Text(story['caption'].toString(), textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)))),
            if (isOwner)
              Positioned(left: 16, bottom: 112, child: Material(
                color: Colors.black.withValues(alpha: .65),
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  onTap: _showStoryInsights,
                  borderRadius: BorderRadius.circular(22),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(mainAxisSize: MainAxisSize.min, children: const [
                      Icon(Icons.visibility_outlined, size: 18, color: Colors.white),
                      SizedBox(width: 6),
                      Text('المشاهدات والتفاعلات', style: TextStyle(fontSize: 11)),
                    ]),
                  ),
                ),
              )),
            Positioned(left: 8, right: 8, bottom: isOwner ? 58 : 116,
              child: _StoryInteractionPanel(key: ValueKey('story-interaction-${story['id']}'), storyId: story['id'].toString(), isOwner: isOwner)),
            if (isOwner)
              Positioned(left: 12, right: 12, bottom: 18,
                child: Center(child: Text('قصتك • اسحب/اضغط للانتقال', style: TextStyle(color: Colors.white70, fontSize: 11)))),
            if (!isOwner)
            Positioned(left: 12, right: 12, bottom: 18,
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _reactions.map((emoji) => IconButton(
                    onPressed: _reacting ? null : () => _react(emoji),
                    icon: Text(emoji, style: const TextStyle(fontSize: 27)),
                  )).toList()),
                Row(children: [
                  Expanded(child: TextField(controller: _reply,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _replyToStory(),
                    decoration: InputDecoration(
                      hintText: 'رد على القصة برسالة...',
                      filled: true, fillColor: Colors.black87,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: Colors.white24)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ))),
                  const SizedBox(width: 6),
                  IconButton(onPressed: _replying ? null : _replyToStory,
                    icon: _replying
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send, color: accent)),
                ]),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}


class _StoryInteractionPanel extends StatefulWidget {
  const _StoryInteractionPanel({super.key, required this.storyId, required this.isOwner});
  final String storyId;
  final bool isOwner;
  @override
  State<_StoryInteractionPanel> createState() => _StoryInteractionPanelState();
}
class _StoryInteractionPanelState extends State<_StoryInteractionPanel> {
  late Future<Map<String, dynamic>?> _future;
  bool _busy = false;
  @override
  void initState() { super.initState(); _future = _load(); }
  Future<Map<String, dynamic>?> _load() async => await Supabase.instance.client
    .from('story_interactions').select('id, interaction_type, prompt, options, decoration')
    .eq('story_id', widget.storyId).maybeSingle();

  Future<void> _create() async {
    final prompt = TextEditingController(), choices = TextEditingController();
    final decoration = TextEditingController(), answer = TextEditingController();
    String type = 'poll';
    final saved = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('إضافة تفاعل للقصة'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(value: type, decoration: const InputDecoration(labelText: 'نوع التفاعل'),
            items: const [
              DropdownMenuItem(value: 'poll', child: Text('استطلاع وتصويت')),
              DropdownMenuItem(value: 'question', child: Text('صندوق سؤال وجواب')),
              DropdownMenuItem(value: 'quiz', child: Text('اختبار ومسابقات')),
              DropdownMenuItem(value: 'music', child: Text('مشاركة موسيقى')),
              DropdownMenuItem(value: 'sticker', child: Text('ملصق')),
            ], onChanged: (v) => refresh(() => type = v ?? 'poll')),
          const SizedBox(height: 8),
          TextField(controller: prompt, maxLength: 120, decoration: InputDecoration(
            labelText: type == 'question' ? 'اكتب سؤال المتابعين' : type == 'quiz' ? 'سؤال المسابقة' : type == 'poll' ? 'سؤال التصويت' : type == 'music' ? 'اسم الأغنية أو رابطها' : 'نص الملصق')),
          if (type == 'poll' || type == 'quiz')
            TextField(controller: choices, maxLines: 2, decoration: const InputDecoration(labelText: 'الخيارات مفصولة بفاصلة', hintText: 'الخيار الأول، الخيار الثاني')),
          if (type == 'quiz')
            TextField(controller: answer, decoration: const InputDecoration(labelText: 'الإجابة الصحيحة (كما في الخيارات)')),
          if (type == 'music' || type == 'sticker')
            TextField(controller: decoration, decoration: InputDecoration(labelText: type == 'music' ? 'الفنان أو رابط الموسيقى' : 'رمز الملصق مثل 🎉')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('نشر التفاعل')),
        ],
      )));
    if (saved != true || !mounted) { prompt.dispose(); choices.dispose(); decoration.dispose(); answer.dispose(); return; }
    final opts = choices.text.split(RegExp(r'[,،]')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    if (prompt.text.trim().isEmpty || ((type == 'poll' || type == 'quiz') && (opts.length < 2 || opts.length > 4)) ||
        (type == 'quiz' && !opts.contains(answer.text.trim()))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل سؤالاً وخيارين إلى أربعة، وحدد الإجابة الصحيحة للاختبار.')));
      prompt.dispose(); choices.dispose(); decoration.dispose(); answer.dispose(); return;
    }
    setState(() => _busy = true);
    try {
      final interaction = await Supabase.instance.client.from('story_interactions').upsert({
        'story_id': widget.storyId, 'owner_id': Supabase.instance.client.auth.currentUser!.id,
        'interaction_type': type, 'prompt': prompt.text.trim(), 'options': opts,
        'decoration': decoration.text.trim().isEmpty ? null : decoration.text.trim(),
      }, onConflict: 'story_id').select('id').single();
      if (type == 'quiz') {
        await Supabase.instance.client.from('story_interaction_keys').upsert({
          'interaction_id': interaction['id'], 'owner_id': Supabase.instance.client.auth.currentUser!.id,
          'correct_answer': answer.text.trim(),
        }, onConflict: 'interaction_id');
      } else {
        await Supabase.instance.client.from('story_interaction_keys').delete().eq('interaction_id', interaction['id']);
      }
      if (mounted) setState(() => _future = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إضافة التفاعل: $e')));
    } finally {
      prompt.dispose(); choices.dispose(); decoration.dispose(); answer.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answer(Map<String, dynamic> item, String value) async {
    if (value.trim().isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('story_interaction_responses').upsert({
        'interaction_id': item['id'], 'user_id': Supabase.instance.client.auth.currentUser!.id, 'answer': value.trim(),
      }, onConflict: 'interaction_id,user_id');
      if (mounted) setState(() => _future = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إرسال إجابتك: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const SizedBox.shrink();
      final item = snap.data;
      if (item == null) return widget.isOwner
        ? Center(child: TextButton.icon(onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add_circle_outline), label: const Text('إضافة استطلاع أو سؤال أو ملصق')))
        : const SizedBox.shrink();
      final type = item['interaction_type'].toString();
      final options = (item['options'] as List? ?? []).map((x) => x.toString()).toList();
      return FutureBuilder<List<Map<String, dynamic>>>(
        future: Supabase.instance.client.from('story_interaction_responses').select('user_id, answer')
          .eq('interaction_id', item['id']),
        builder: (context, responseSnap) {
          final responses = responseSnap.data ?? [];
          final uid = Supabase.instance.client.auth.currentUser!.id;
          final mineRows = responses.where((r) => r['user_id'] == uid).toList();
          final mine = mineRows.isEmpty ? null : mineRows.first['answer'].toString();
          final decorative = type == 'music' || type == 'sticker';
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .78), borderRadius: BorderRadius.circular(15), border: Border.all(color: accent.withValues(alpha: .5))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(item['prompt'].toString(), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (decorative) Text(type == 'music' ? '🎵 ${item['decoration'] ?? item['prompt']}' : '${item['decoration'] ?? '✨'} ${item['prompt']}', style: const TextStyle(fontSize: 18)),
              if (type == 'question')
                _QuestionResponseField(enabled: !widget.isOwner && mine == null, existing: mine,
                  onSend: (v) => _answer(item, v)),
              if (type == 'poll' || type == 'quiz')
                Wrap(spacing: 6, runSpacing: 2, alignment: WrapAlignment.center, children: options.map((option) =>
                  OutlinedButton(onPressed: widget.isOwner || mine != null || _busy ? null : () => _answer(item, option),
                    style: OutlinedButton.styleFrom(foregroundColor: mine == option ? accent : Colors.white),
                    child: Text(option))).toList()),
              if (type == 'quiz' && mine != null)
                FutureBuilder<bool>(
                  future: Supabase.instance.client.rpc('check_story_quiz_answer', params: {
                    'p_interaction_id': item['id'], 'p_answer': mine,
                  }).then((value) => value == true),
                  builder: (context, result) => result.hasData
                    ? Text(result.data! ? 'إجابة صحيحة 🎉' : 'إجابة غير صحيحة، بالتوفيق بالمرة القادمة',
                        style: TextStyle(color: result.data! ? accent : Colors.orangeAccent))
                    : const SizedBox(height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              if (widget.isOwner && !decorative) ...[
                Text('عدد المشاركات: ${responses.length}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                if (type == 'question')
                  ...responses.take(5).map((r) => Align(alignment: Alignment.centerRight,
                    child: Padding(padding: const EdgeInsets.only(top: 4),
                      child: Text('• ${r['answer']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))))),
                if (type == 'poll' || type == 'quiz')
                  ...options.map((option) {
                    final count = responses.where((r) => r['answer'] == option).length;
                    return Padding(padding: const EdgeInsets.only(top: 3), child: Row(children: [
                      Expanded(child: Text(option, style: const TextStyle(fontSize: 11))),
                      Text('$count', style: const TextStyle(fontSize: 11, color: accent)),
                    ]));
                  }),
              ],
              if (widget.isOwner) TextButton.icon(onPressed: _create, icon: const Icon(Icons.edit, size: 15), label: const Text('تعديل التفاعل')),
            ]),
          );
        },
      );
    },
  );
}
class _QuestionResponseField extends StatefulWidget {
  const _QuestionResponseField({required this.enabled, required this.existing, required this.onSend});
  final bool enabled; final String? existing; final ValueChanged<String> onSend;
  @override State<_QuestionResponseField> createState() => _QuestionResponseFieldState();
}
class _QuestionResponseFieldState extends State<_QuestionResponseField> {
  final controller = TextEditingController();
  @override void dispose() { controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => widget.existing != null
    ? Text('إجابتك: ${widget.existing}', style: const TextStyle(color: accent))
    : Row(children: [
        Expanded(child: TextField(controller: controller, enabled: widget.enabled, maxLength: 180,
          decoration: const InputDecoration(hintText: 'اكتب إجابتك...', counterText: '', isDense: true),
          onSubmitted: (v) { widget.onSend(v); controller.clear(); })),
        IconButton(onPressed: !widget.enabled ? null : () { widget.onSend(controller.text); controller.clear(); },
          icon: const Icon(Icons.send, color: accent)),
      ]);
}

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _search = TextEditingController();
  int _tab = 0;
  Future<List<dynamic>>? _results;
  late Future<List<Map<String, dynamic>>> _trending;

  @override
  void initState() {
    super.initState();
    _results = _searchUsers('');
    _trending = _loadTrending();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<Set<String>> _blockedUsers(String currentId) async {
    final rows = await Supabase.instance.client.from('user_blocks')
      .select('blocker_id, blocked_id')
      .or('blocker_id.eq.$currentId,blocked_id.eq.$currentId');
    final blocked = <String>{};
    for (final row in rows) {
      final blocker = row['blocker_id'].toString();
      final target = row['blocked_id'].toString();
      blocked.add(blocker == currentId ? target : blocker);
    }
    return blocked;
  }

  Future<List<Map<String, dynamic>>> _searchUsers(String value) async {
    final client = Supabase.instance.client;
    final currentId = client.auth.currentUser?.id;
    if (currentId == null) return [];
    var request = client.from('profiles').select('id, username, avatar_path');
    if (value.trim().isNotEmpty) {
      request = request.ilike('username', '%${value.trim()}%');
    }
    final rows = await request.limit(50);
    final blocked = await _blockedUsers(currentId);
    return List<Map<String, dynamic>>.from(rows)
      .where((row) => row['id'] != currentId && !blocked.contains(row['id'].toString()))
      .take(30).toList();
  }

  Future<List<Map<String, dynamic>>> _loadTrending() async {
    final client = Supabase.instance.client;
    final since = DateTime.now().subtract(const Duration(days: 7)).toUtc().toIso8601String();
    final rows = await client.from('post_hashtags')
      .select('hashtag, post_id, posts!inner(created_at)')
      .gte('posts.created_at', since)
      .limit(500);
    final counts = <String, int>{};
    for (final row in rows) {
      final tag = row['hashtag'].toString();
      counts[tag] = (counts[tag] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(12).map((e) => {'hashtag': e.key, 'count': e.value}).toList();
  }

  Future<List<Map<String, dynamic>>> _searchHashtags(String value) async {
    final client = Supabase.instance.client;
    final term = value.trim().replaceFirst(RegExp(r'^#'), '').toLowerCase();
    var request = client.from('post_hashtags').select('hashtag, post_id');
    if (term.isNotEmpty) request = request.ilike('hashtag', '%$term%');
    final rows = await request.limit(500);
    final counts = <String, int>{};
    for (final row in rows) {
      final tag = row['hashtag'].toString();
      counts[tag] = (counts[tag] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(40).map((e) => {'hashtag': e.key, 'count': e.value}).toList();
  }

  Future<List<DemoVideo>> _searchVideos(String value) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return [];
    final blocked = await _blockedUsers(user.id);
    var request = client.from('posts')
      .select('id, author_id, caption, media_path, thumbnail_path, moderation_status, created_at')
      .eq('post_type', 'video')
      .eq('visibility', 'public')
      .eq('moderation_status', 'approved');
    final term = value.trim().replaceFirst(RegExp(r'^#'), '');
    if (term.isNotEmpty && !value.trim().startsWith('#')) {
      request = request.ilike('caption', '%$term%');
    }
    final rows = await request.order('created_at', ascending: false).limit(60);
    final visible = rows.where((r) => !blocked.contains(r['author_id'].toString())).toList();
    if (visible.isEmpty) return [];
    final ids = visible.map((r) => r['author_id'] as String).toSet().toList();
    final profiles = await client.from('profiles').select('id, username').inFilter('id', ids);
    final names = {for (final p in profiles) p['id'].toString(): '@${p['username'] ?? 'user'}'};
    final results = <DemoVideo>[];
    for (final row in visible) {
      final postId = row['id'].toString();
      final authorId = row['author_id'].toString();
      final path = row['media_path']?.toString() ?? '';
      if (path.isEmpty) continue;
      try {
        final url = await client.storage.from('vedoro-videos').createSignedUrl(path, 3600);
        String? thumbnail;
        final thumbPath = row['thumbnail_path']?.toString();
        if (thumbPath != null && thumbPath.isNotEmpty) {
          try { thumbnail = await client.storage.from('vedoro-thumbnails').createSignedUrl(thumbPath, 3600); } catch (_) {}
        }
        results.add(DemoVideo(
          postId: postId,
          authorId: authorId,
          url: url,
          thumbnailUrl: thumbnail,
          user: names[authorId] ?? '@vedoro',
          caption: (row['caption'] ?? '').toString(),
          music: 'الصوت الأصلي',
          likes: '0',
        ));
      } catch (_) {}
    }
    if (value.trim().startsWith('#')) {
      final tag = value.trim().substring(1).toLowerCase();
      final tagged = await client.from('post_hashtags').select('post_id').eq('hashtag', tag);
      final taggedIds = tagged.map((r) => r['post_id'].toString()).toSet();
      return results.where((v) => taggedIds.contains(v.postId)).toList();
    }
    return results;
  }

  void _onSearch(String value) {
    setState(() {
      if (_tab == 0) _results = _searchUsers(value);
      if (_tab == 1) _results = _searchHashtags(value);
      if (_tab == 2) _results = _searchVideos(value);
    });
  }

  void _selectHashtag(String tag) {
    setState(() {
      _tab = 2;
      _search.text = '#$tag';
      _results = _searchVideos('#$tag');
    });
  }

  Widget _userResults(List<Map<String, dynamic>> users) {
    if (users.isEmpty) return const Center(child: Text('ما لقينا حسابات مطابقة.', style: TextStyle(color: Colors.white54)));
    return ListView.separated(
      itemCount: users.length,
      separatorBuilder: (_, __) => const Divider(color: Colors.white12),
      itemBuilder: (context, index) {
        final item = users[index];
        final username = (item['username'] ?? 'user').toString();
        return ListTile(
          leading: VedoroAvatar(path: item['avatar_path']?.toString(), radius: 23),
          title: Text('@$username', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text('عضو في VEDORO'),
          trailing: const Icon(Icons.person_outline, color: Colors.white38),
        );
      },
    );
  }

  Widget _hashtagResults(List<Map<String, dynamic>> tags) {
    if (tags.isEmpty) return const Center(child: Text('ماكو هاشتاقات حالياً. أضف # إلى وصف فيديوك.', style: TextStyle(color: Colors.white54)));
    return ListView.separated(
      itemCount: tags.length,
      separatorBuilder: (_, __) => const Divider(color: Colors.white12),
      itemBuilder: (context, index) {
        final tag = tags[index];
        return ListTile(
          leading: const CircleAvatar(backgroundColor: Color(0x229B6DFF), child: Icon(Icons.tag, color: accent)),
          title: Text('#${tag['hashtag']}', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('${tag['count']} منشور'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 15, color: Colors.white38),
          onTap: () => _selectHashtag(tag['hashtag'].toString()),
        );
      },
    );
  }

  Widget _videoResults(List<DemoVideo> videos) {
    if (videos.isEmpty) return const Center(child: Text('ما لقينا فيديوهات. جرّب كلمة أو هاشتاق ثاني.', style: TextStyle(color: Colors.white54)));
    return ListView.separated(
      itemCount: videos.length,
      separatorBuilder: (_, __) => const Divider(color: Colors.white12),
      itemBuilder: (context, index) {
        final video = videos[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(width: 62, height: 76,
              child: video.thumbnailUrl != null
                ? Image.network(video.thumbnailUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.white10, child: Icon(Icons.play_arrow)))
                : const ColoredBox(color: Colors.white10, child: Icon(Icons.play_arrow))),
          ),
          title: Text(video.user, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(video.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.play_circle_outline, color: accent, size: 30),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
            Scaffold(backgroundColor: background, body: SafeArea(
              child: VideoFeedItem(video: video, active: true, onVideoUploaded: () {}),
            )))),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(
    padding: const EdgeInsets.all(18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 10),
      TextField(
        controller: _search,
        onChanged: _onSearch,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: _tab == 0 ? 'ابحث عن مستخدم...' : _tab == 1 ? 'ابحث عن هاشتاق...' : 'ابحث عن فيديو أو #هاشتاق...',
          suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () {
            _search.clear();
            _onSearch('');
          }),
          filled: true, fillColor: Colors.white10,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 12),
      SegmentedButton<int>(
        segments: [
          ButtonSegment(value: 0, label: Text(appTranslateText(appLocale.value.languageCode, 'مستخدمون')), icon: Icon(Icons.people_outline)),
          ButtonSegment(value: 1, label: Text(appTranslateText(appLocale.value.languageCode, 'هاشتاقات')), icon: Icon(Icons.tag)),
          ButtonSegment(value: 2, label: Text(appTranslateText(appLocale.value.languageCode, 'فيديوهات')), icon: Icon(Icons.play_circle_outline)),
        ],
        selected: {_tab},
        onSelectionChanged: (value) {
          final nextTab = value.first;
          setState(() {
            _tab = nextTab;
            if (nextTab == 0) _results = _searchUsers(_search.text);
            if (nextTab == 1) _results = _searchHashtags(_search.text);
            if (nextTab == 2) _results = _searchVideos(_search.text);
          });
        },
        showSelectedIcon: false,
      ),
      if (_tab == 0 && _search.text.isEmpty) ...[
        const SizedBox(height: 12),
        const Text('الهاشتاقات الرائجة هذا الأسبوع', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        SizedBox(height: 42, child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _trending,
          builder: (context, snap) {
            final tags = snap.data ?? [];
            if (tags.isEmpty) return const Align(alignment: Alignment.centerLeft, child: Text('ابدأ بإضافة هاشتاقات لفيديوهاتك', style: TextStyle(color: Colors.white38, fontSize: 12)));
            return ListView(scrollDirection: Axis.horizontal, children: tags.map((tag) =>
              Padding(padding: const EdgeInsets.only(right: 7), child: ActionChip(
                label: Text('#${tag['hashtag']}'),
                onPressed: () => _selectHashtag(tag['hashtag'].toString()),
                backgroundColor: const Color(0x229B6DFF),
              ))).toList());
          },
        )),
      ],
      const SizedBox(height: 10),
      Expanded(child: FutureBuilder<List<dynamic>>(
        future: _results,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: accent));
          }
          if (snapshot.hasError) {
            return Center(child: Text('تعذر البحث: ${snapshot.error}', textAlign: TextAlign.center));
          }
          final rows = snapshot.data ?? [];
          if (_tab == 0) return _userResults(rows.cast<Map<String, dynamic>>());
          if (_tab == 1) return _hashtagResults(rows.cast<Map<String, dynamic>>());
          return _videoResults(rows.cast<DemoVideo>());
        },
      )),
    ]),
  ));
}

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}
class _MessagesPageState extends State<MessagesPage> {
  late Future<List<Map<String, dynamic>>> _chats;
  RealtimeChannel? _membershipChannel;
  @override
  void initState() {
    super.initState();
    _chats = _loadChats();
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid != null) {
      _membershipChannel = Supabase.instance.client
        .channel('my-conversations-$uid')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversation_members',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
          callback: (_) {
            if (mounted) setState(() => _chats = _loadChats());
          },
        )
        ..subscribe();
    }
  }
  @override
  void dispose() {
    if (_membershipChannel != null) {
      Supabase.instance.client.removeChannel(_membershipChannel!);
    }
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadChats() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final memberships = await client.from('conversation_members')
      .select('conversation_id').eq('user_id', uid);
    final ids = memberships.map((x) => x['conversation_id'] as String).toList();
    if (ids.isEmpty) return [];
    final conversations = await client.from('conversations')
      .select('id, is_group, name').inFilter('id', ids);
    final latest = <String, Map<String, dynamic>>{
      for (final c in conversations)
        c['id'].toString(): {
          'conversation_id': c['id'].toString(),
          'is_group': c['is_group'] == true,
          'name': c['name'],
          'body': 'ابدأ المحادثة',
        }
    };
    try {
      final messages = await client.from('messages')
        .select('conversation_id, body, sender_id, created_at')
        .inFilter('conversation_id', ids).order('created_at', ascending: false).limit(100);
      for (final row in messages) {
        final chat = latest[row['conversation_id'].toString()];
        if (chat != null && chat['body'] == 'ابدأ المحادثة') {
          chat['body'] = row['body'];
          chat['sender_id'] = row['sender_id'];
          chat['created_at'] = row['created_at'];
        }
      }
    } catch (_) {
      // Keep the conversation list available even if preview loading fails.
    }
    return latest.values.toList();
  }

  Future<void> _newChat() async {
    final client = Supabase.instance.client;
    final query = TextEditingController();
    final chosen = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('ابدأ محادثة جديدة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: query, autofocus: true, onChanged: (_) => refresh(() {}),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'اكتب اسم المستخدم')),
            const SizedBox(height: 8),
            SizedBox(height: 250, child: FutureBuilder<List<Map<String, dynamic>>>(
              future: client.from('profiles').select('id, username, avatar_path').ilike('username', '%${query.text.trim()}%').limit(20)
                .then((rows) => List<Map<String, dynamic>>.from(rows).where((r) => r['id'] != client.auth.currentUser!.id).toList()),
              builder: (ctx, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: accent));
                return ListView(children: (snap.data ?? []).map((u) => ListTile(
                  leading: VedoroAvatar(path: u['avatar_path']?.toString(), radius: 22),
                  title: Text('@${u['username']}'),
                  onTap: () => Navigator.pop(ctx, u),
                )).toList());
              },
            )),
          ]),
        ),
      )),
    );
    query.dispose();
    if (chosen == null || !mounted) return;
    try {
      final uid = client.auth.currentUser!.id;
      final conversation = await client.from('conversations')
        .insert({'created_by': uid, 'is_group': false}).select('id').single();
      final conversationId = conversation['id'] as String;
      await client.from('conversation_members').insert([
        {'conversation_id': conversationId, 'user_id': uid},
        {'conversation_id': conversationId, 'user_id': chosen['id']},
      ]);
      if (!mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(
        conversationId: conversationId, title: '@${chosen['username']}',
      ))).then((_) { if (mounted) setState(() => _chats = _loadChats()); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر بدء المحادثة: $e')));
    }
  }

  Future<void> _newGroup() async {
    final client = Supabase.instance.client;
    final nameController = TextEditingController();
    final searchController = TextEditingController();
    final selected = <String>{};
    final group = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 12),
          child: SizedBox(height: 520, child: Column(children: [
            const Text('إنشاء مجموعة جديدة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            TextField(controller: nameController, maxLength: 40, onChanged: (_) => refresh(() {}), decoration: const InputDecoration(labelText: 'اسم المجموعة')),
            TextField(controller: searchController, onChanged: (_) => refresh(() {}),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث عن أعضاء')),
            Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
              future: client.from('profiles').select('id, username, avatar_path')
                .ilike('username', '%${searchController.text.trim()}%').limit(40)
                .then((rows) => List<Map<String, dynamic>>.from(rows)
                  .where((r) => r['id'] != client.auth.currentUser!.id).toList()),
              builder: (ctx, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: accent));
                return ListView(children: (snap.data ?? []).map((u) {
                  final id = u['id'].toString();
                  return CheckboxListTile(
                    value: selected.contains(id), activeColor: accent,
                    onChanged: (v) => refresh(() { if (v == true) { selected.add(id); } else { selected.remove(id); } }),
                    secondary: VedoroAvatar(path: u['avatar_path']?.toString(), radius: 20),
                    title: Text('@${u['username']}'),
                  );
                }).toList());
              },
            )),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: nameController.text.trim().isEmpty || selected.isEmpty ? null :
                () => Navigator.pop(ctx, {'name': nameController.text.trim(), 'members': selected.toList()}),
              child: Text('إنشاء المجموعة (${selected.length})'),
            )),
          ])),
        ),
      )),
    );
    nameController.dispose();
    searchController.dispose();
    if (group == null || !mounted) return;
    try {
      final uid = client.auth.currentUser!.id;
      final conversation = await client.from('conversations').insert({
        'created_by': uid, 'is_group': true, 'name': group['name'],
      }).select('id').single();
      final conversationId = conversation['id'].toString();
      await client.from('conversation_members').insert([
        {'conversation_id': conversationId, 'user_id': uid},
        for (final id in (group['members'] as List<String>))
          {'conversation_id': conversationId, 'user_id': id},
      ]);
      if (!mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(
        conversationId: conversationId, title: group['name'].toString(),
      ))).then((_) { if (mounted) setState(() => _chats = _loadChats()); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إنشاء المجموعة: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(20, 18, 16, 10), child: Row(children: [
      const Expanded(child: Text('الرسائل', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold))),
      
        IconButton(onPressed: () => setState(() => _chats = _loadChats()), icon: const Icon(Icons.refresh_rounded), tooltip: 'تحديث المحادثات'),
        IconButton(onPressed: _newGroup, icon: const Icon(Icons.group_add_outlined, color: accent), tooltip: 'إنشاء مجموعة'),
        IconButton(onPressed: _newChat, icon: const Icon(Icons.edit_square, color: accent), tooltip: 'محادثة جديدة'),
      ])),
    const Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 6), child: StoryTray()),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _chats,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
              if (snap.hasError) return Center(child: Text('تعذر تحميل المحادثات: ${snap.error}'));
              final chats = snap.data ?? [];
              if (chats.isEmpty) return const Center(child: Text('ما عندك محادثات بعد. اضغط زر القلم لبدء محادثة.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)));
              return ListView.separated(
                itemCount: chats.length, separatorBuilder: (_, __) => const Divider(color: Colors.white12),
                itemBuilder: (context, i) {
                  final item = chats[i];
                  return ListTile(
                    leading: const VedoroAvatar(radius: 23),
                    title: Text(item['is_group'] == true ? (item['name'] ?? 'مجموعة VEDORO').toString() : 'محادثة VEDORO'),
                    subtitle: Text((item['body'] ?? 'ابدأ المحادثة').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(
                      conversationId: item['conversation_id'].toString(), title: item['is_group'] == true ? (item['name'] ?? 'مجموعة').toString() : 'محادثة',
                    ))).then((_) { if (mounted) setState(() => _chats = _loadChats()); }),
                  );
                },
              );
            },
          ),
    ),
  ]));
}


class ChatAudioMessage extends StatefulWidget {
  const ChatAudioMessage({super.key, required this.url});
  final String url;
  @override
  State<ChatAudioMessage> createState() => _ChatAudioMessageState();
}

class _ChatAudioMessageState extends State<ChatAudioMessage> {
  late final AudioPlayer _player;
  bool _playing = false;
  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _player.playerStateStream.listen((state) {
      if (mounted) setState(() => _playing = state.playing);
    });
    _player.setUrl(widget.url);
  }
  @override
  void dispose() { _player.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    IconButton(
      visualDensity: VisualDensity.compact,
      onPressed: () async {
        if (_playing) { await _player.pause(); }
        else {
          if (_player.processingState == ProcessingState.completed) await _player.seek(Duration.zero);
          await _player.play();
        }
      },
      icon: Icon(_playing ? Icons.pause_circle_filled : Icons.play_circle_fill, color: accent, size: 34),
    ),
    const Icon(Icons.graphic_eq_rounded, color: accent, size: 27),
    const SizedBox(width: 6),
    StreamBuilder<Duration>(
      stream: _player.positionStream,
      builder: (context, snap) {
        final position = snap.data ?? Duration.zero;
        return Text('${position.inMinutes.toString().padLeft(2,'0')}:${(position.inSeconds % 60).toString().padLeft(2,'0')}',
          style: const TextStyle(fontSize: 11, color: Colors.white70));
      },
    ),
  ]);
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.conversationId, required this.title});
  final String conversationId;
  final String title;
  @override
  State<ChatPage> createState() => _ChatPageState();
}
class _ChatPageState extends State<ChatPage> {
  final _input = TextEditingController();
  final AudioRecorder _voiceRecorder = AudioRecorder();
  bool _recordingVoice = false;
  String? _voicePath;
  late Future<List<Map<String, dynamic>>> _messages;
  bool _sending = false;
  bool _otherTyping = false;
  String? _otherUserId;
  Map<String, dynamic>? _otherPresence;
  Timer? _presenceRefresh;
  Map<String, dynamic>? _replyTo;
  Timer? _typingDebounce;
  Timer? _typingExpiry;
  RealtimeChannel? _channel;
  RealtimeChannel? _incomingCallChannel;
  bool _incomingPromptOpen = false;
  static const _reactionEmojis = ['❤️', '😂', '😮', '😢', '🔥', '👏'];
  @override
  void initState() {
    super.initState();
    _messages = _load();
    _watchIncomingCalls();
    _loadOtherPresence();
    _presenceRefresh = Timer.periodic(const Duration(minutes: 1), (_) => _loadOtherPresence());
    _channel = Supabase.instance.client.channel('chat-' + widget.conversationId)
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'messages',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'conversation_id', value: widget.conversationId),
        callback: (_) { if (mounted) setState(() => _messages = _load()); },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'message_reactions',
        callback: (_) { if (mounted) setState(() => _messages = _load()); },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'chat_typing_status',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'conversation_id', value: widget.conversationId),
        callback: (_) => _refreshTyping(),
      )..subscribe();
  }
  @override
  void dispose() {
    _presenceRefresh?.cancel();
    _incomingCallChannel?.unsubscribe();
    _typingDebounce?.cancel();
    _typingExpiry?.cancel();
    _publishTyping(false);
    _input.dispose();
    _voiceRecorder.dispose();
    if (_channel != null) Supabase.instance.client.removeChannel(_channel!);
    super.dispose();
  }
  void _watchIncomingCalls() {
    _incomingCallChannel = Supabase.instance.client
      .channel('incoming-calls-${widget.conversationId}-${Supabase.instance.client.auth.currentUser!.id}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'call_sessions',
        callback: (_) => _checkIncomingCall(),
      )
      ..subscribe();
    _checkIncomingCall();
  }

  Future<void> _checkIncomingCall() async {
    if (!mounted || _incomingPromptOpen) return;
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final rows = await client.from('call_participants')
        .select('call_id,status,call_sessions!inner(id,conversation_id,created_by,call_type,status)')
        .eq('user_id', uid).inFilter('status', ['invited','ringing'])
        .eq('call_sessions.conversation_id', widget.conversationId)
        .eq('call_sessions.status', 'ringing').limit(1);
      if (rows.isEmpty || !mounted) return;
      final row = Map<String,dynamic>.from(rows.first);
      final session = Map<String,dynamic>.from(row['call_sessions'] as Map);
      if (session['created_by'] == uid) return;
      _incomingPromptOpen = true;
      final accepted = await showDialog<bool>(
        context: context, barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('مكالمة واردة'),
          content: Text(session['call_type'] == 'audio' ? 'لديك مكالمة صوتية واردة' : 'لديك مكالمة فيديو واردة'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رفض')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('قبول')),
          ],
        ),
      );
      _incomingPromptOpen = false;
      if (!mounted) return;
      if (accepted == true) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => VedoroCallPage(
          callId: session['id'].toString(), conversationId: widget.conversationId,
          callType: session['call_type'].toString(), isCaller: false, title: widget.title,
        )));
      } else {
        await client.from('call_participants').update({'status':'declined'})
          .eq('call_id', session['id']).eq('user_id', uid);
      }
    } catch (_) { _incomingPromptOpen = false; }
  }

  Future<void> _startOutgoingCall(String type) async {
    final client = Supabase.instance.client;
    try {
      final members = await client.from('conversation_members')
        .select('user_id').eq('conversation_id', widget.conversationId);
      final ids = members.map((r) => r['user_id'].toString()).toSet().toList();
      if (ids.length < 2) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا يوجد مشاركون للاتصال')));
        return;
      }
      final uid = client.auth.currentUser!.id;
      final call = await client.from('call_sessions').insert({
        'conversation_id': widget.conversationId, 'created_by': uid,
        'call_type': type, 'status': 'ringing',
      }).select('id').single();
      final callId = call['id'].toString();
      await client.from('call_participants').insert(ids.map((id) => {
        'call_id': callId, 'user_id': id,
        'status': id == uid ? 'joined' : 'ringing',
      }).toList());
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => VedoroCallPage(
        callId: callId, conversationId: widget.conversationId,
        callType: type, isCaller: true, title: widget.title,
      )));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر بدء المكالمة: $e')));
    }
  }

  Future<void> _loadOtherPresence() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final members = await client.from('conversation_members').select('user_id').eq('conversation_id', widget.conversationId);
      final other = members.map((x) => x['user_id'].toString()).firstWhere((id) => id != uid, orElse: () => '');
      if (other.isEmpty) return;
      final result = await client.rpc('get_profile_presence', params: {'p_user_id': other});
      Map<String,dynamic>? row;
      if (result is List && result.isNotEmpty) row = Map<String,dynamic>.from(result.first);
      if (mounted) setState(() { _otherUserId = other; _otherPresence = row; });
    } catch (_) {}
  }
  String _presenceLabel() {
    final presence = _otherPresence;
    if (presence == null) return '';
    if (presence['is_online'] == true) return 'متصل الآن';
    final raw = presence['last_seen_at']?.toString();
    if (raw == null) return '';
    final time = DateTime.tryParse(raw)?.toLocal();
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'آخر ظهور قبل لحظات';
    if (diff.inMinutes < 60) return 'آخر ظهور منذ ${diff.inMinutes} د';
    if (diff.inHours < 24) return 'آخر ظهور منذ ${diff.inHours} س';
    return 'آخر ظهور منذ ${diff.inDays} يوم';
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final rows = await client.from('messages').select('id, sender_id, body, created_at, read_at, message_type, media_path, media_mime, reply_to_message_id')
      .eq('conversation_id', widget.conversationId).order('created_at');
    final messages = List<Map<String, dynamic>>.from(rows);
    final unreadIds = messages.where((m) => m['sender_id'] != client.auth.currentUser!.id && m['read_at'] == null)
      .map((m) => m['id'].toString()).toList();
    if (unreadIds.isNotEmpty) {
      final readAt = DateTime.now().toUtc().toIso8601String();
      await client.from('messages').update({'read_at': readAt}).inFilter('id', unreadIds);
      for (final message in messages) {
        if (unreadIds.contains(message['id'].toString())) message['read_at'] = readAt;
      }
    }
    final ids = messages.map((m) => m['sender_id'].toString()).toSet().toList();
    if (ids.isNotEmpty) {
      final profiles = await client.from('profiles').select('id, username, avatar_path').inFilter('id', ids);
      final byId = {for (final p in profiles) p['id'].toString(): p};
      for (final message in messages) { message['sender_profile'] = byId[message['sender_id'].toString()]; }
    }
    final replyIds = messages.map((m) => m['reply_to_message_id']).where((v) => v != null).map((v) => v.toString()).toSet().toList();
    if (replyIds.isNotEmpty) {
      final replyRows = await client.from('messages').select('id,body,message_type').inFilter('id', replyIds);
      final replyMap = {for (final r in replyRows) r['id'].toString(): r};
      for (final message in messages) {
        final replyId = message['reply_to_message_id']?.toString();
        if (replyId != null) message['reply_message'] = replyMap[replyId];
      }
    }
    for (final message in messages) {
      final path = message['media_path']?.toString();
      if (path != null && path.isNotEmpty) {
        try {
          message['media_url'] = await client.storage.from('vedoro-chat-media').createSignedUrl(path, 3600);
        } catch (_) {
          message['media_url'] = null;
        }
      }
    }
    if (messages.isNotEmpty) {
      final messageIds = messages.map((m) => m['id'].toString()).toList();
      final reactionRows = await client.from('message_reactions')
          .select('message_id,user_id,emoji')
          .inFilter('message_id', messageIds);
      final grouped = <String, List<Map<String, dynamic>>>{};
      for (final reaction in reactionRows) {
        grouped.putIfAbsent(reaction['message_id'].toString(), () => []).add(Map<String, dynamic>.from(reaction));
      }
      for (final message in messages) {
        message['reactions'] = grouped[message['id'].toString()] ?? <Map<String, dynamic>>[];
      }
    }
    return messages;
  }
  Future<void> _publishTyping(bool typing) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('chat_typing_status').upsert({
        'conversation_id': widget.conversationId,
        'user_id': uid,
        'is_typing': typing,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {}
  }
  void _handleTyping(String value) {
    _typingDebounce?.cancel();
    _typingExpiry?.cancel();
    if (value.trim().isEmpty) {
      _publishTyping(false);
      return;
    }
    _typingDebounce = Timer(const Duration(milliseconds: 450), () => _publishTyping(true));
    _typingExpiry = Timer(const Duration(seconds: 3), () => _publishTyping(false));
  }
  Future<void> _refreshTyping() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final rows = await Supabase.instance.client.from('chat_typing_status')
          .select('user_id,is_typing,updated_at')
          .eq('conversation_id', widget.conversationId)
          .neq('user_id', uid);
      final now = DateTime.now().toUtc();
      final active = rows.any((r) {
        if (r['is_typing'] != true) return false;
        final updated = DateTime.tryParse(r['updated_at'].toString());
        return updated != null && now.difference(updated).inSeconds < 5;
      });
      if (mounted && active != _otherTyping) setState(() => _otherTyping = active);
    } catch (_) {}
  }
  Future<void> _editMessage(Map<String, dynamic> message) async {
    final controller = TextEditingController(text: message['body']?.toString() ?? '');
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل الرسالة'),
        content: TextField(controller: controller, autofocus: true, maxLength: 5000, maxLines: 4,
          decoration: const InputDecoration(hintText: 'اكتب النص الجديد')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    controller.dispose();
    if (updated == null || updated.isEmpty || updated == message['body'] || !mounted) return;
    try {
      await Supabase.instance.client.from('messages').update({
        'body': updated, 'edited_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', message['id'].toString());
      if (mounted) setState(() => _messages = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تعديل الرسالة: $e')));
    }
  }

  Future<void> _deleteMessage(String messageId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الرسالة؟'),
        content: const Text('سيتم حذف الرسالة من المحادثة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Supabase.instance.client.from('messages').delete().eq('id', messageId);
      if (mounted) setState(() => _messages = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حذف الرسالة: $e')),
      );
    }
  }
  void _startReply(Map<String, dynamic> message) {
    setState(() => _replyTo = message);
  }
  Future<void> _toggleReaction(String messageId, String emoji) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final existing = await client.from('message_reactions')
          .select('id')
          .eq('message_id', messageId)
          .eq('user_id', uid)
          .eq('emoji', emoji)
          .maybeSingle();
      if (existing != null) {
        await client.from('message_reactions').delete().eq('id', existing['id']);
      } else {
        await client.from('message_reactions').insert({
          'message_id': messageId, 'user_id': uid, 'emoji': emoji,
        });
      }
      if (mounted) setState(() => _messages = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إضافة التفاعل: $e')),
      );
    }
  }
  Future<void> _showReactions(String messageId, {required bool canDelete, Map<String, dynamic>? message}) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: _reactionEmojis.map((emoji) => InkWell(
              onTap: () { Navigator.pop(ctx); _toggleReaction(messageId, emoji); },
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(emoji, style: const TextStyle(fontSize: 30)),
              ),
            )).toList(),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.reply, color: accent),
            title: const Text('الرد على الرسالة'),
            onTap: () {
              Navigator.pop(ctx);
              _load().then((rows) {
                for (final found in rows) {
                  if (found['id'].toString() == messageId && mounted) {
                    _startReply(found);
                    break;
                  }
                }
              });
            },
          ),
          if (canDelete && message != null && (message['message_type'] ?? 'text') == 'text') ListTile(
            leading: const Icon(Icons.edit_outlined, color: accent),
            title: const Text('تعديل الرسالة'),
            onTap: () { Navigator.pop(ctx); _editMessage(message); },
          ),
          if (canDelete) ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
            title: const Text('حذف الرسالة'),
            onTap: () { Navigator.pop(ctx); _deleteMessage(messageId); },
          ),
        ]),
      )),
    );
  }
  Future<void> _toggleVoiceRecording() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _sending) return;
    if (!_recordingVoice) {
      try {
        if (!await _voiceRecorder.hasPermission()) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسمح باستخدام المايكروفون أولاً')));
          return;
        }
        _voicePath = '${Directory.systemTemp.path}/vedoro_chat_${DateTime.now().microsecondsSinceEpoch}.m4a';
        await _voiceRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100),
          path: _voicePath!,
        );
        if (mounted) setState(() => _recordingVoice = true);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر بدء التسجيل: $e')));
      }
      return;
    }
    try {
      final stoppedPath = await _voiceRecorder.stop();
      if (mounted) setState(() => _recordingVoice = false);
      if (stoppedPath == null) return;
      final file = File(stoppedPath);
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('التسجيل فارغ أو أكبر من 15 ميغابايت')));
        return;
      }
      setState(() => _sending = true);
      final path = '${widget.conversationId}/${user.id}/${DateTime.now().microsecondsSinceEpoch}.m4a';
      await Supabase.instance.client.storage.from('vedoro-chat-media').uploadBinary(
        path, bytes, fileOptions: const FileOptions(contentType: 'audio/mp4', upsert: false),
      );
      await Supabase.instance.client.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_id': user.id,
        'body': '🎤 رسالة صوتية',
        'message_type': 'audio',
        'media_path': path,
        'media_mime': 'audio/mp4',
      });
      if (mounted) setState(() => _messages = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إرسال التسجيل: $e')));
    } finally {
      if (mounted) setState(() { _sending = false; _recordingVoice = false; });
    }
  }

  Future<void> _pickAndSendMedia(bool video) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _sending) return;
    try {
      final picker = ImagePicker();
      final picked = video
          ? await picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 2))
          : await picker.pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      final limit = video ? 50 * 1024 * 1024 : 10 * 1024 * 1024;
      if (bytes.length > limit) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(video ? 'حجم الفيديو يجب ألا يتجاوز 50 ميغابايت' : 'حجم الصورة يجب ألا يتجاوز 10 ميغابايت'),
        ));
        return;
      }
      final ext = picked.name.contains('.') ? picked.name.split('.').last.toLowerCase() : (video ? 'mp4' : 'jpg');
      const imageTypes = {'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp', 'heic': 'image/heic'};
      const videoTypes = {'mp4': 'video/mp4', 'mov': 'video/quicktime', 'webm': 'video/webm'};
      final mime = (video ? videoTypes : imageTypes)[ext];
      if (mime == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('صيغة الملف غير مدعومة')));
        return;
      }
      setState(() => _sending = true);
      final path = '${widget.conversationId}/${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
      await Supabase.instance.client.storage.from('vedoro-chat-media').uploadBinary(
        path, bytes, fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      await Supabase.instance.client.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_id': user.id,
        'body': video ? '🎬 فيديو' : '📷 صورة',
        'message_type': video ? 'video' : 'image',
        'media_path': path,
        'media_mime': mime,
      });
      if (mounted) setState(() => _messages = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إرسال الملف: $e')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
  Future<void> _showMediaOptions() async {
    await showModalBottomSheet<void>(
      context: context, backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.image_outlined, color: accent), title: const Text('إرسال صورة'),
          onTap: () { Navigator.pop(ctx); _pickAndSendMedia(false); }),
        ListTile(leading: const Icon(Icons.video_library_outlined, color: accent), title: const Text('إرسال فيديو'),
          onTap: () { Navigator.pop(ctx); _pickAndSendMedia(true); }),
      ])),
    );
  }
  Future<void> _openVideo(String url) async {
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatVideoPage(url: url)));
  }
  Future<void> _blockUser() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final members = await client.from('conversation_members')
        .select('user_id').eq('conversation_id', widget.conversationId);
      final other = members.map((m) => m['user_id'].toString()).firstWhere((id) => id != uid, orElse: () => '');
      if (other.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ما لقينا الطرف الآخر بالمحادثة')));
        return;
      }
      final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('حظر هذا الحساب؟'),
        content: const Text('بعد الحظر لن يتمكن هذا الحساب من إرسال رسائل إليك، ولن تتمكن أنت أيضاً من مراسلته.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حظر')),
        ],
      ));
      if (confirmed != true || !mounted) return;
      await client.from('user_blocks').insert({'blocker_id': uid, 'blocked_id': other});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حظر الحساب')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حظر الحساب: $e')));
    }
  }

  Future<String?> _otherMemberId() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return null;
    final members = await Supabase.instance.client.from('conversation_members')
      .select('user_id').eq('conversation_id', widget.conversationId);
    return members.map((m) => m['user_id'].toString()).firstWhere((id) => id != uid, orElse: () => '');
  }

  Future<void> _restrictUser() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final other = await _otherMemberId();
      if (other == null || other.isEmpty) return;
      final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('تقييد هذا الحساب؟'),
        content: const Text('سيُمنع هذا الحساب من التعليق على منشوراتك ومراسلتك. لن يُحظر ولن يصله إشعار بالتقييد.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تقييد')),
        ],
      ));
      if (confirmed != true || !mounted) return;
      await client.from('user_restrictions').insert({'restrictor_id': uid, 'restricted_id': other});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تقييد الحساب')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().contains('23505') ? 'هذا الحساب مقيّد بالفعل.' : 'تعذر تقييد الحساب: $e')));
    }
  }

  Future<void> _reportAccount() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    final other = await _otherMemberId();
    if (other == null || other.isEmpty) return;
    const reasons = ['انتحال شخصية', 'إزعاج أو تنمّر', 'احتيال أو محتوى مضلل', 'نشر محتوى مخالف', 'سبب آخر'];
    final reason = await showModalBottomSheet<String>(context: context, showDragHandle: true,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const ListTile(title: Text('الإبلاغ عن الحساب')),
        ...reasons.map((r) => ListTile(title: Text(r), onTap: () => Navigator.pop(ctx, r))),
      ])));
    if (reason == null || !mounted) return;
    try {
      await client.from('profile_reports').insert({'reporter_id': uid, 'reported_user_id': other, 'reason': reason});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('وصل بلاغ الحساب. شكراً لمساعدتنا.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().contains('23505') ? 'سبق وأبلغت عن هذا الحساب.' : 'تعذر إرسال البلاغ: $e')));
    }
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    final user = Supabase.instance.client.auth.currentUser;
    if (body.isEmpty || user == null || _sending) return;
    setState(() => _sending = true);
    try {
      await Supabase.instance.client.from('messages').insert({
        'conversation_id': widget.conversationId, 'sender_id': user.id, 'body': body,
        if (_replyTo != null) 'reply_to_message_id': _replyTo!['id'],
      });
      _input.clear();
      _publishTyping(false);
      if (mounted) setState(() { _replyTo = null; _messages = _load(); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إرسال الرسالة: $e')));
    } finally { if (mounted) setState(() => _sending = false); }
  }
  @override
  Widget build(BuildContext context) {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 16)),
            if (_presenceLabel().isNotEmpty)
              Text(_presenceLabel(), style: TextStyle(fontSize: 11, color: _otherPresence?['is_online'] == true ? Colors.greenAccent : Colors.white60)),
          ],
        ),
        actions: [
          IconButton(tooltip: 'مكالمة صوتية', onPressed: () => _startOutgoingCall('audio'), icon: const Icon(Icons.call, color: accent)),
          IconButton(tooltip: 'مكالمة فيديو', onPressed: () => _startOutgoingCall('video'), icon: const Icon(Icons.videocam, color: accent)),
          IconButton(tooltip: 'تحديث المحادثة', onPressed: () => setState(() => _messages = _load()), icon: const Icon(Icons.refresh)),
          PopupMenuButton<String>(
            onSelected: (value) { if (value == 'restrict') _restrictUser(); if (value == 'report') _reportAccount(); if (value == 'block') _blockUser(); },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'restrict', child: Text('تقييد الحساب')),
              PopupMenuItem(value: 'report', child: Text('الإبلاغ عن الحساب')),
              PopupMenuItem(value: 'block', child: Text('حظر الحساب')),
            ],
            icon: const Icon(Icons.more_vert),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _messages,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: accent));
            final rows = snap.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(14), itemCount: rows.length,
              itemBuilder: (context, i) {
                final mine = rows[i]['sender_id'] == uid;
                final profile = rows[i]['sender_profile'] as Map<String, dynamic>?;
                return Padding(padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.end, children: [
                    if (!mine) ...[VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 15), const SizedBox(width: 7)],
                    Flexible(child: GestureDetector(
                      onLongPress: () => _showReactions(rows[i]['id'].toString(), canDelete: mine, message: rows[i]),
                      child: Container(padding: const EdgeInsets.all(12), constraints: const BoxConstraints(maxWidth: 280),
                      decoration: BoxDecoration(color: mine ? accent.withValues(alpha: .35) : Colors.white12, borderRadius: BorderRadius.circular(16)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (!mine) Text('@${profile?['username'] ?? 'user'}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                        if (rows[i]['reply_message'] != null)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 7),
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8)),
                            child: Text('↪ ${rows[i]['reply_message']['body'] ?? 'مرفق'}',
                              maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Colors.white70)),
                          ),
                        if (rows[i]['message_type'] == 'image' && rows[i]['media_url'] != null)
                          GestureDetector(
                            onTap: () => showDialog<void>(context: context, builder: (ctx) => Dialog(
                              backgroundColor: Colors.black,
                              child: InteractiveViewer(child: Image.network(rows[i]['media_url'].toString(), fit: BoxFit.contain)),
                            )),
                            child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(
                              rows[i]['media_url'].toString(), width: 220, height: 190, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, size: 48),
                            )),
                          ),
                        if (rows[i]['message_type'] == 'video')
                          InkWell(
                            onTap: rows[i]['media_url'] == null ? null : () => _openVideo(rows[i]['media_url'].toString()),
                            child: Container(width: 220, height: 130, decoration: BoxDecoration(
                              color: Colors.black26, borderRadius: BorderRadius.circular(10)),
                              child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Icon(Icons.play_circle_fill, size: 52, color: accent),
                                Text('تشغيل الفيديو'),
                              ]),
                            ),
                          ),
                        if (rows[i]['message_type'] == 'audio' && rows[i]['media_url'] != null)
                          ChatAudioMessage(url: rows[i]['media_url'].toString()),
                        if ((rows[i]['message_type'] ?? 'text') == 'text')
                          Text(rows[i]['body'].toString()),
                        if (rows[i]['edited_at'] != null)
                          const Padding(padding: EdgeInsets.only(top: 3), child: Text('تم التعديل', style: TextStyle(fontSize: 9, color: Colors.white54))),
                        if (mine) Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            rows[i]['read_at'] == null ? 'تم الإرسال' : 'تمت القراءة',
                            style: TextStyle(fontSize: 10, color: rows[i]['read_at'] == null ? Colors.white54 : const Color(0xFFBFA4FF)),
                          ),
                        ),
                        if ((rows[i]['reactions'] as List? ?? []).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Wrap(
                              spacing: 5,
                              runSpacing: 4,
                              children: (() {
                                final reactions = rows[i]['reactions'] as List;
                                final counts = <String, int>{};
                                for (final reaction in reactions) {
                                  final emoji = reaction['emoji'].toString();
                                  counts[emoji] = (counts[emoji] ?? 0) + 1;
                                }
                                return counts.entries.map((entry) => InkWell(
                                  onTap: () => _toggleReaction(rows[i]['id'].toString(), entry.key),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: reactions.any((r) => r['emoji'] == entry.key && r['user_id'] == uid)
                                          ? accent.withValues(alpha: .3) : Colors.black26,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text('${entry.key} ${entry.value}', style: const TextStyle(fontSize: 12)),
                                  ),
                                )).toList();
                              })(),
                            ),
                          ),
                      ]))),
                    ),
                    if (mine) ...[const SizedBox(width: 7), VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 15)],
                  ]));
              },
            );
          },
        )),
        SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 12), child: Row(children: [
          IconButton(onPressed: _sending ? null : _showMediaOptions, icon: const Icon(Icons.add_circle_outline, color: accent)),
          IconButton(onPressed: _sending ? null : _toggleVoiceRecording, icon: Icon(_recordingVoice ? Icons.stop_circle_rounded : Icons.mic_none_rounded, color: _recordingVoice ? Colors.redAccent : accent), tooltip: _recordingVoice ? 'إيقاف وإرسال التسجيل' : 'تسجيل رسالة صوتية'),
          Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_recordingVoice) const Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(bottom: 4), child: Text('يسجل الآن... اضغط إيقاف لإرسال الصوت', style: TextStyle(color: Colors.redAccent, fontSize: 11)))),
            if (_otherTyping) const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(left: 12, bottom: 4), child: Text('يكتب الآن...', style: TextStyle(color: accent, fontSize: 11)))),
            if (_replyTo != null) Container(
              margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: accent.withValues(alpha: .16), borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                Expanded(child: Text('الرد على: ${_replyTo!['body'] ?? 'مرفق'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))),
                IconButton(onPressed: () => setState(() => _replyTo = null), icon: const Icon(Icons.close, size: 16)),
              ]),
            ),
            TextField(controller: _input, textInputAction: TextInputAction.send,
            onChanged: _handleTyping,
            onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: 'اكتب رسالة...', filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none))),
          ])),
          IconButton(onPressed: _sending ? null : _send, icon: const Icon(Icons.send, color: accent)),
        ]))),
      ]),
    );
  }
}


class AudioCoverPreview extends StatefulWidget {
  const AudioCoverPreview({super.key, this.thumbnailUrl, this.videoUrl});
  final String? thumbnailUrl;
  final String? videoUrl;
  @override
  State<AudioCoverPreview> createState() => _AudioCoverPreviewState();
}

class _AudioCoverPreviewState extends State<AudioCoverPreview> {
  VideoPlayerController? _controller;
  @override
  void initState() {
    super.initState();
    if (widget.videoUrl != null) {
      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl!))
        ..initialize().then((_) async {
          await _controller!.setVolume(0);
          if (mounted) setState(() {});
        }).catchError((_) {});
    }
  }
  @override
  void dispose() { _controller?.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final ready = _controller?.value.isInitialized == true;
    if (widget.thumbnailUrl != null && widget.thumbnailUrl!.isNotEmpty) {
      return Image.network(widget.thumbnailUrl!, fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _videoOrFallback(ready));
    }
    return _videoOrFallback(ready);
  }
  Widget _videoOrFallback(bool ready) {
    if (ready) {
      return FittedBox(fit: BoxFit.cover, child: SizedBox(
        width: _controller!.value.size.width,
        height: _controller!.value.size.height,
        child: VideoPlayer(_controller!),
      ));
    }
    return const ColoredBox(color: Color(0xFF241A3B), child: Center(child: Icon(Icons.music_note_rounded, size: 42, color: accent)));
  }
}

class AudioDetailsPage extends StatefulWidget {
  const AudioDetailsPage({super.key, required this.audioSourcePostId, required this.onUploaded});
  final String audioSourcePostId;
  final VoidCallback onUploaded;
  @override
  State<AudioDetailsPage> createState() => _AudioDetailsPageState();
}

class _AudioDetailsPageState extends State<AudioDetailsPage> {
  late Future<Map<String, dynamic>> _audio;
  bool _openingCreate = false;
  @override
  void initState() { super.initState(); _audio = _loadAudio(); }

  Future<Map<String, dynamic>> _loadAudio() async {
    final client = Supabase.instance.client;
    final sourceId = widget.audioSourcePostId;
    final rows = await client.from('posts')
        .select('id, author_id, caption, media_path, thumbnail_path, audio_source_post_id, created_at')
        .or('id.eq.$sourceId,audio_source_post_id.eq.$sourceId')
        .eq('post_type', 'video')
        .eq('visibility', 'public')
        .eq('moderation_status', 'approved')
        .order('created_at', ascending: false)
        .limit(1000);
    final sourceRows = rows.where((row) => row['id'].toString() == sourceId).toList();
    if (sourceRows.isEmpty) throw Exception('الصوت غير متاح أو تم حذف الفيديو الأصلي.');
    final source = sourceRows.first;
    final sourceMediaPath = source['media_path']?.toString() ?? '';
    String? sourceVideoUrl;
    if (sourceMediaPath.isNotEmpty) {
      try { sourceVideoUrl = await client.storage.from('vedoro-videos').createSignedUrl(sourceMediaPath, 3600); } catch (_) {}
    }
    final authorIds = rows.map((row) => row['author_id'].toString()).toSet().toList();
    final profiles = await client.from('profiles').select('id, username').inFilter('id', authorIds);
    final useCountResult = await client.rpc('get_audio_use_count', params: {'p_audio_source_post_id': sourceId});
    final names = <String, String>{for (final p in profiles) p['id'].toString(): '@${p['username'] ?? 'user'}'};
    final items = <Map<String, dynamic>>[];
    final usersWhoUsed = <String>{};
    for (final row in rows) {
      final id = row['id'].toString();
      final authorId = row['author_id'].toString();
      if (id != sourceId) usersWhoUsed.add(authorId);
      final mediaPath = row['media_path']?.toString() ?? '';
      if (mediaPath.isEmpty) continue;
      String? videoUrl;
      String? thumbnailUrl;
      try { videoUrl = await client.storage.from('vedoro-videos').createSignedUrl(mediaPath, 3600); } catch (_) {}
      final thumbPath = row['thumbnail_path']?.toString();
      if (thumbPath != null && thumbPath.isNotEmpty) {
        try { thumbnailUrl = await client.storage.from('vedoro-thumbnails').createSignedUrl(thumbPath, 3600); } catch (_) {}
      }
      if (videoUrl != null) items.add({
        'id': id, 'username': names[authorId] ?? '@vedoro',
        'caption': (row['caption'] ?? '').toString(),
        'video_url': videoUrl, 'thumbnail_url': thumbnailUrl,
        'is_original': id == sourceId,
      });
    }
    String? sourceThumb;
    final sourceThumbPath = source['thumbnail_path']?.toString();
    if (sourceThumbPath != null && sourceThumbPath.isNotEmpty) {
      try { sourceThumb = await client.storage.from('vedoro-thumbnails').createSignedUrl(sourceThumbPath, 3600); } catch (_) {}
    }
    return {
      'title': 'الصوت الأصلي - ${names[source['author_id'].toString()] ?? '@vedoro'}',
      'owner': names[source['author_id'].toString()] ?? '@vedoro',
      'thumbnail_url': sourceThumb, 'source_video_url': sourceVideoUrl,
      'items': items, 'use_count': (useCountResult as num).toInt(),
    };
  }

  Future<void> _useAudio(String label) async {
    if (_openingCreate) return;
    setState(() => _openingCreate = true);
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => CreateVideoSheet(
        audioSourcePostId: widget.audioSourcePostId,
        audioLabel: label,
        onUploaded: () {
          widget.onUploaded();
          if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
        },
      ),
    );
    if (mounted) setState(() => _openingCreate = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الصوت')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _audio,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
        if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('تعذر تحميل الصوت: ${snapshot.error}', textAlign: TextAlign.center)));
        final data = snapshot.data!;
        final items = (data['items'] as List).cast<Map<String, dynamic>>();
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(
                width: 104, height: 104,
                child: AudioCoverPreview(thumbnailUrl: data['thumbnail_url']?.toString(), videoUrl: data['source_video_url']?.toString()),
              )),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(data['title'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text(data['owner'].toString(), style: const TextStyle(color: Colors.white60)),
                const SizedBox(height: 8),
                Row(children: [const Icon(Icons.video_library_outlined, size: 17, color: accent), const SizedBox(width: 5), Text('${data['use_count']} مستخدم استخدموا هذا الصوت', style: const TextStyle(fontSize: 12, color: Colors.white70))]),
              ])),
            ]),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _openingCreate ? null : () => _useAudio(data['title'].toString()),
              icon: const Icon(Icons.add_rounded), label: const Text('استخدم هذا الصوت'),
              style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
            ),
          )),
          const Padding(padding: EdgeInsets.fromLTRB(18, 20, 18, 10), child: Align(alignment: Alignment.centerRight, child: Text('الفيديوهات التي استخدمت هذا الصوت', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)))),
          Expanded(child: items.isEmpty
            ? const Center(child: Text('لا توجد فيديوهات بهذا الصوت بعد', style: TextStyle(color: Colors.white54)))
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 10, childAspectRatio: .58),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatVideoPage(url: item['video_url'].toString()))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Stack(fit: StackFit.expand, children: [
                        if (item['thumbnail_url'] != null)
                          Image.network(item['thumbnail_url'], fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF241A3B), child: Icon(Icons.play_arrow_rounded, color: Colors.white)))
                        else
                          const ColoredBox(color: Color(0xFF241A3B), child: Icon(Icons.play_arrow_rounded, color: Colors.white)),
                        const Align(alignment: Alignment.center, child: Icon(Icons.play_circle_fill_rounded, size: 34, color: Colors.white70)),
                        if (item['is_original'] == true) const Positioned(top: 6, right: 6, child: Icon(Icons.music_note_rounded, color: Colors.white, size: 18)),
                      ]))),
                      const SizedBox(height: 5),
                      Text(item['username'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      Text(item['caption'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.white54)),
                    ]),
                  );
                },
              ),
          ),
        ]);
      },
    ),
  );
}

class ChatVideoPage extends StatefulWidget {
  const ChatVideoPage({super.key, required this.url});
  final String url;
  @override
  State<ChatVideoPage> createState() => _ChatVideoPageState();
}
class _ChatVideoPageState extends State<ChatVideoPage> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialized;
  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialized = _controller.initialize().then((_) { if (mounted) setState(() {}); });
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مشاهدة الفيديو')),
    body: Center(child: FutureBuilder<void>(
      future: _initialized,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('تعذر تشغيل الفيديو');
        if (snapshot.connectionState != ConnectionState.done) return const CircularProgressIndicator(color: accent);
        return AspectRatio(aspectRatio: _controller.value.aspectRatio, child: Stack(
          alignment: Alignment.center, children: [
            VideoPlayer(_controller),
            IconButton(iconSize: 64, color: Colors.white, icon: Icon(_controller.value.isPlaying ? Icons.pause_circle : Icons.play_circle),
              onPressed: () { setState(() { _controller.value.isPlaying ? _controller.pause() : _controller.play(); }); }),
          ],
        ));
      },
    )),
  );
}

class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({super.key, required this.userId});
  final String userId;
  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  late Future<Map<String, dynamic>> _data;
  @override
  void initState() { super.initState(); _data = _load(); }

  Future<Map<String, dynamic>> _load() async {
    final client = Supabase.instance.client;
    final viewer = client.auth.currentUser;
    if (viewer == null) throw Exception('سجّل الدخول أولاً');
    if (viewer.id == widget.userId) throw Exception('هذا ملفك الشخصي');
    final profile = await client.from('profiles')
      .select('id, username, display_name, bio, avatar_path, cover_path, is_private, is_verified, show_profile_views')
      .eq('id', widget.userId).single();
    if (profile['show_profile_views'] != false) {
      try {
        await client.from('profile_views').insert({'profile_id': widget.userId, 'viewer_id': viewer.id});
      } on PostgrestException catch (e) {
        // A repeat visit on the same UTC day is intentionally counted only once.
        if (e.code != '23505') rethrow;
      }
    }
    final follows = await client.from('follows').select('follower_id')
      .eq('follower_id', viewer.id).eq('followed_id', widget.userId);
    final posts = await client.from('posts').select('id')
      .eq('author_id', widget.userId).eq('moderation_status', 'approved').eq('visibility', 'public');
    final followers = await client.from('follows').select('follower_id')
      .eq('followed_id', widget.userId);
    return {'profile': profile, 'following': follows.isNotEmpty, 'posts': posts.length, 'followers': followers.length};
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الملف الشخصي')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
        if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('تعذر فتح الملف الشخصي: ${snap.error}', textAlign: TextAlign.center)));
        final data = snap.data!;
        final p = Map<String, dynamic>.from(data['profile'] as Map);
        final private = p['is_private'] == true;
        final avatar = p['avatar_path']?.toString();
        final avatarUrl = avatar == null || avatar.isEmpty ? null : Supabase.instance.client.storage.from('vedoro-avatars').getPublicUrl(avatar);
        return ListView(padding: const EdgeInsets.all(20), children: [
          const SizedBox(height: 18),
          Center(child: CircleAvatar(radius: 48, backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl), child: avatarUrl == null ? const Icon(Icons.person, size: 48) : null)),
          const SizedBox(height: 12),
          Center(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text((p['display_name'] ?? p['username'] ?? 'مستخدم').toString(), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
            if (p['is_verified'] == true) const Padding(padding: EdgeInsets.only(right: 5), child: Icon(Icons.verified, color: Color(0xFF36A3FF))),
          ])),
          Center(child: Text('@${p['username'] ?? 'user'}', style: const TextStyle(color: Colors.white60))),
          if ((p['bio'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(p['bio'].toString(), textAlign: TextAlign.center)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _ProfileStat(value: '${data['posts']}', label: 'منشورات'),
            _ProfileStat(value: '${data['followers']}', label: 'المتابعون'),
          ]),
          const SizedBox(height: 20),
          if (private && data['following'] != true)
            const Center(child: Text('هذا الحساب خاص. تابع الحساب لرؤية منشوراته.', style: TextStyle(color: Colors.white60)))
          else
            const Center(child: Text('تم فتح الملف الشخصي وتسجيل الزيارة إذا كان سجل الزيارات مفعّلاً.', style: TextStyle(color: Colors.white54))),
        ]);
      },
    ),
  );
}

class ProfileViewsPage extends StatefulWidget {
  const ProfileViewsPage({super.key});
  @override
  State<ProfileViewsPage> createState() => _ProfileViewsPageState();
}

class _ProfileViewsPageState extends State<ProfileViewsPage> {
  late Future<List<Map<String, dynamic>>> _views;
  @override
  void initState() { super.initState(); _views = _load(); }
  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final rows = await client.from('profile_views').select('viewer_id, viewed_at')
      .eq('profile_id', uid).order('viewed_at', ascending: false).limit(100);
    final ids = rows.map((r) => r['viewer_id'].toString()).toSet().toList();
    final profiles = ids.isEmpty ? [] : await client.from('profiles')
      .select('id, username, display_name, avatar_path').inFilter('id', ids);
    final byId = {for (final p in profiles) p['id'].toString(): p};
    return rows.map((r) => <String, dynamic>{...Map<String, dynamic>.from(r), 'profile': byId[r['viewer_id'].toString()]}).toList();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('زيارات الملف الشخصي'), actions: [
      IconButton(onPressed: () => setState(() => _views = _load()), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _views,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
        if (snap.hasError) return Center(child: Text('تعذر تحميل الزيارات: ${snap.error}'));
        final rows = snap.data ?? [];
        if (rows.isEmpty) return const Center(child: Text('ما عندك زيارات جديدة لحد الآن 💜'));
        return ListView.separated(
          itemCount: rows.length, separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final p = rows[i]['profile'] as Map?;
            final when = DateTime.tryParse(rows[i]['viewed_at'].toString())?.toLocal();
            return ListTile(
              leading: VedoroAvatar(path: p?['avatar_path']?.toString(), radius: 22),
              title: Text((p?['display_name'] ?? '@${p?['username'] ?? 'user'}').toString()),
              subtitle: Text('@${p?['username'] ?? 'user'} • ${when == null ? '' : when.toString().substring(0, 16)}'),
              onTap: p == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfilePage(userId: p['id'].toString()))),
            );
          },
        );
      },
    ),
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Future<Map<String, int>> _stats;
  late Future<Map<String, dynamic>> _profile;
  late Future<List<Map<String, dynamic>>> _highlights;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _stats = _loadStats();
    _profile = _loadProfile();
    _highlights = _loadHighlights();
  }

  Future<List<Map<String, dynamic>>> _loadHighlights() async {
    final rows = await Supabase.instance.client.from('story_highlights')
      .select('id, title, position, story_highlight_items(id, stories(media_path, media_type))')
      .eq('user_id', Supabase.instance.client.auth.currentUser!.id)
      .order('position').order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> _loadProfile() async {
    final user = Supabase.instance.client.auth.currentUser!;
    final row = await Supabase.instance.client.from('profiles')
      .select('username, display_name, bio, avatar_path, cover_path, is_private, is_verified, verification_status, last_username_change_at, last_display_name_change_at')
      .eq('id', user.id).maybeSingle();
    return row ?? {
      'username': user.userMetadata?['username'] ?? 'user',
      'display_name': user.userMetadata?['display_name'] ?? 'عضو جديد',
      'bio': '',
    };
  }


  Future<void> _changeCover() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _editing) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 86, maxWidth: 1800,
      );
      if (picked == null || !mounted) return;
      final file = File(picked.path);
      if (await file.length() > 5 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حجم صورة الغلاف يجب أن يكون أقل من 5 ميغابايت')),
        );
        return;
      }
      final ext = picked.path.split('.').last.toLowerCase();
      const types = {'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'};
      final mime = types[ext];
      if (mime == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الصيغ المدعومة: JPG و PNG و WEBP')),
        );
        return;
      }
      setState(() => _editing = true);
      final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
      await Supabase.instance.client.storage.from('vedoro-covers').upload(
        path, file, fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      await Supabase.instance.client.from('profiles').update({
        'cover_path': path,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', user.id);
      if (!mounted) return;
      setState(() => _profile = _loadProfile());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث صورة الغلاف 💜')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تغيير صورة الغلاف: $e')),
      );
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _createStoryHighlight() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || _editing) return;
    try {
      final rows = await client.from('stories')
        .select('id, user_id, media_path, media_type, caption, created_at, expires_at')
        .eq('user_id', user.id)
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false);
      final stories = List<Map<String, dynamic>>.from(rows);
      if (!mounted) return;
      if (stories.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ما عندك قصص نشطة حالياً حتى تضيفها للمميزة.')),
        );
        return;
      }
      final titleController = TextEditingController(text: 'قصصي');
      final selected = <String>{stories.first['id'].toString()};
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, refresh) => AlertDialog(
            title: const Text('إنشاء قصة مميزة'),
            content: SizedBox(
              width: double.maxFinite,
              height: 390,
              child: Column(children: [
                TextField(
                  controller: titleController,
                  maxLength: 24,
                  decoration: const InputDecoration(labelText: 'اسم المجموعة'),
                ),
                const SizedBox(height: 8),
                Expanded(child: ListView.builder(
                  itemCount: stories.length,
                  itemBuilder: (context, index) {
                    final story = stories[index];
                    final id = story['id'].toString();
                    final isVideo = story['media_type'] == 'video';
                    return CheckboxListTile(
                      value: selected.contains(id),
                      activeColor: accent,
                      onChanged: (value) => refresh(() {
                        if (value == true) { selected.add(id); } else { selected.remove(id); }
                      }),
                      title: Text(isVideo ? 'قصة فيديو' : 'قصة صورة'),
                      subtitle: Text((story['caption'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                      secondary: Icon(isVideo ? Icons.videocam_outlined : Icons.image_outlined, color: accent),
                    );
                  },
                )),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
              FilledButton(
                onPressed: selected.isEmpty || titleController.text.trim().isEmpty
                  ? null : () => Navigator.pop(dialogContext, true),
                child: const Text('حفظ بالمميزة'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) { titleController.dispose(); return; }
      setState(() => _editing = true);
      final group = await client.from('story_highlights').insert({
        'user_id': user.id,
        'title': titleController.text.trim(),
        'position': 0,
      }).select('id').single();
      final groupId = group['id'].toString();
      try {
        final chosen = stories.where((story) => selected.contains(story['id'].toString())).toList();
        await client.from('story_highlight_items').insert([
          for (var i = 0; i < chosen.length; i++)
            {'highlight_id': groupId, 'story_id': chosen[i]['id'], 'position': i}
        ]);
      } catch (_) {
        try { await client.from('story_highlights').delete().eq('id', groupId); } catch (_) {}
        rethrow;
      }
      if (mounted) {
        setState(() => _highlights = _loadHighlights());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ القصص بالمميزة وستبقى في ملفك دائماً 💜')),
        );
      }
      titleController.dispose();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ القصص المميزة: $e')),
      );
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _openStoryHighlight(Map<String, dynamic> highlight) async {
    try {
      final rows = await Supabase.instance.client.from('story_highlight_items')
        .select('position, stories(id, user_id, media_path, media_type, caption, created_at, expires_at)')
        .eq('highlight_id', highlight['id'])
        .order('position');
      final stories = <Map<String, dynamic>>[];
      for (final row in rows) {
        final story = row['stories'];
        if (story is Map) stories.add(Map<String, dynamic>.from(story));
      }
      if (!mounted) return;
      if (stories.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('هذه المجموعة فارغة.')));
        return;
      }
      Navigator.push(context, MaterialPageRoute(
        builder: (_) => StoryViewerPage(stories: stories),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح القصص المميزة: $e')),
      );
    }
  }

  Future<void> _deleteStoryHighlight(String id) async {
    try {
      await Supabase.instance.client.from('story_highlights').delete().eq('id', id);
      if (mounted) setState(() => _highlights = _loadHighlights());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حذف المجموعة: $e')),
      );
    }
  }

  Future<void> _requestVerification() async {
    try {
      await Supabase.instance.client.rpc('request_vedoro_verification');
      if (!mounted) return;
      setState(() => _profile = _loadProfile());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرسال طلب التوثيق إلى الإدارة للمراجعة 💜')),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().toLowerCase().contains('100000')
        ? 'لازم يكون عندك 100 ألف متابع على الأقل حتى تقدم طلب التوثيق.'
        : e.toString().toLowerCase().contains('already')
          ? 'عندك طلب توثيق معلّق أو حسابك موثّق بالفعل.'
          : 'تعذر إرسال طلب التوثيق: $e';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _changeAvatar() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _editing) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (picked == null || !mounted) return;
      final file = File(picked.path);
      final size = await file.length();
      if (size > 5 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حجم الصورة يجب أن يكون أقل من 5 ميغابايت')),
        );
        return;
      }
      final ext = picked.path.split('.').last.toLowerCase();
      const types = {'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'};
      final mime = types[ext];
      if (mime == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الصيغ المدعومة: JPG و PNG و WEBP')),
        );
        return;
      }
      setState(() => _editing = true);
      final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
      final storage = Supabase.instance.client.storage.from('vedoro-avatars');
      await storage.upload(
        path,
        file,
        fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      await Supabase.instance.client.from('profiles').update({
        'avatar_path': path,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', user.id);
      if (!mounted) return;
      setState(() => _profile = _loadProfile());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث صورتك الشخصية 💜')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تغيير الصورة: $e')),
      );
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _editProfile(Map<String, dynamic> current) async {
    final username = TextEditingController(text: current['username']?.toString() ?? '');
    final displayName = TextEditingController(text: current['display_name']?.toString() ?? '');
    final bio = TextEditingController(text: current['bio']?.toString() ?? '');
    final lastUsernameChange = DateTime.tryParse(current['last_username_change_at']?.toString() ?? '');
    final lastDisplayNameChange = DateTime.tryParse(current['last_display_name_change_at']?.toString() ?? '');
    final usernameAvailableAt = lastUsernameChange?.add(const Duration(days: 30));
    final displayNameAvailableAt = lastDisplayNameChange?.add(const Duration(days: 7));
    final now = DateTime.now();
    final usernameLocked = usernameAvailableAt != null && now.isBefore(usernameAvailableAt);
    final displayNameLocked = displayNameAvailableAt != null && now.isBefore(displayNameAvailableAt);
    String cooldownText(DateTime? availableAt, int intervalDays) {
      if (availableAt == null || !now.isBefore(availableAt)) {
        return 'يمكن التغيير مرة كل $intervalDays يوم';
      }
      final remainingDays = (availableAt.difference(now).inHours / 24).ceil();
      return 'يمكن التغيير بعد $remainingDays يوم';
    }
    final formKey = GlobalKey<FormState>();
    final save = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.edit_rounded, color: accent, size: 17),
              const SizedBox(width: 6),
              const Text('تعديل الملف الشخصي', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: username,
              enabled: !usernameLocked,
              decoration: InputDecoration(
                labelText: 'اسم المستخدم',
                helperText: cooldownText(usernameAvailableAt, 30),
              ),
              textDirection: TextDirection.ltr,
              validator: (v) {
                final value = (v ?? '').trim().toLowerCase();
                if (value.length < 3 || value.length > 20) return 'اسم المستخدم يجب أن يكون من 3 إلى 20 حرفاً';
                if (!RegExp(r'^[a-z0-9_]+
            ),
            TextFormField(controller: bio, maxLength: 160, maxLines: 3, decoration: const InputDecoration(labelText: 'نبذة عنك')),
            const SizedBox(height: 12),
            FilledButton(onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            }, style: FilledButton.styleFrom(backgroundColor: accent, minimumSize: const Size.fromHeight(46)), child: const Text('حفظ التغييرات')),
          ])),
        ),
      )),
    );
    if (save == true) {
      setState(() => _editing = true);
      try {
        final normalizedUsername = username.text.trim().toLowerCase();
        final normalizedName = displayName.text.trim();
        final normalizedBio = bio.text.trim();
        final changes = <String, dynamic>{
          'updated_at': DateTime.now().toUtc().toIso8601String(),
          if (normalizedUsername != (current['username'] ?? '').toString().trim().toLowerCase())
            'username': normalizedUsername,
          if (normalizedName != (current['display_name'] ?? '').toString().trim())
            'display_name': normalizedName,
          if (normalizedBio != (current['bio'] ?? '').toString().trim())
            'bio': normalizedBio,
        };
        if (changes.length > 1) {
          await Supabase.instance.client.from('profiles').update(changes)
            .eq('id', Supabase.instance.client.auth.currentUser!.id);
        }
        if (mounted) {
          setState(() => _profile = _loadProfile());
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث ملفك الشخصي 💜')));
        }
      } catch (e) {
        if (mounted) {
          final errorText = e.toString();
          final message = errorText.contains('username_change_cooldown')
              ? 'ما تگدر تغيّر اليوزر إلا بعد مرور 30 يوم على آخر تغيير.'
              : errorText.contains('display_name_change_cooldown')
                  ? 'ما تگدر تغيّر الاسم الظاهر إلا بعد مرور 7 أيام على آخر تغيير.'
                  : errorText.contains('profiles_username_normalized_unique_idx') ||
                          errorText.contains('23505')
                      ? 'اسم المستخدم محجوز بالفعل، اختَر اسماً آخر.'
                      : 'تعذر تحديث الملف: $e';
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        }
      } finally {
        if (mounted) setState(() => _editing = false);
      }
    }
    username.dispose(); displayName.dispose(); bio.dispose();
  }

  Future<Map<String, int>> _loadStats() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return {'videos': 0, 'followers': 0, 'following': 0, 'likes': 0};
    final results = await Future.wait([
      client.from('posts').select('id').eq('author_id', user.id).eq('moderation_status', 'approved'),
      client.from('follows').select('follower_id').eq('followed_id', user.id),
      client.from('follows').select('followed_id').eq('follower_id', user.id),
    ]);
    final posts = results[0] as List;
    var totalLikes = 0;
    if (posts.isNotEmpty) {
      final postIds = posts.map((post) => post['id'].toString()).toList();
      final likeRows = await client.from('post_likes')
          .select('post_id')
          .inFilter('post_id', postIds);
      totalLikes = likeRows.length;
    }
    return {
      'videos': posts.length,
      'followers': (results[1] as List).length,
      'following': (results[2] as List).length,
      'likes': totalLikes,
    };
  }

  Future<void> _refreshProfile() async {
    setState(() {
      _profile = _loadProfile();
      _stats = _loadStats();
      _highlights = _loadHighlights();
    });
    await Future.wait([_profile, _stats, _highlights]);
  }

  Widget _profileAction(IconData icon, String label, VoidCallback onTap) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: accent, size: 22),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return SafeArea(
      child: Column(
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _profile,
            builder: (context, profileSnapshot) {
              final p = profileSnapshot.data ?? {};
              final username = (p['username'] ?? 'user').toString();
              final displayName = (p['display_name'] ?? username).toString();
              final bio = (p['bio'] ?? '').toString();
              final avatarPath = p['avatar_path']?.toString();
              final avatarUrl = avatarPath == null || avatarPath.isEmpty
                  ? null
                  : Supabase.instance.client.storage.from('vedoro-avatars').getPublicUrl(avatarPath);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 5, 12, 2),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'الإعدادات',
                          onPressed: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => SettingsPage(
                              onEditProfile: () async {
                                final current = await _profile;
                                if (mounted) _editProfile(current);
                              },
                            ),
                          )),
                          icon: const Icon(Icons.menu_rounded, size: 27),
                        ),
                        IconButton(
                          tooltip: 'تحديث الصفحة',
                          onPressed: _editing ? null : _refreshProfile,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                        const Spacer(),
                        if (p['is_verified'] == true)
                          const Padding(
                            padding: EdgeInsets.only(left: 5),
                            child: Icon(Icons.verified_rounded, color: Color(0xFF36A3FF), size: 19),
                          ),
                        Text('@$username', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 5),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70),
                        const Spacer(),
                        IconButton(
                          tooltip: 'زيارات الملف الشخصي',
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileViewsPage())),
                          icon: const Icon(Icons.visibility_outlined, size: 24),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: FutureBuilder<Map<String, int>>(
                            future: _stats,
                            builder: (context, statsSnapshot) {
                              final stats = statsSnapshot.data ?? {'videos': 0, 'followers': 0, 'following': 0};
                              return Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _ProfileStat(value: '${stats['videos'] ?? 0}', label: 'منشورات'),
                                  InkWell(
                                    onTap: () => Navigator.push(context, MaterialPageRoute(
                                      builder: (_) => FollowListPage(userId: user!.id, showFollowers: true),
                                    )),
                                    child: _ProfileStat(value: '${stats['followers'] ?? 0}', label: 'المتابعون'),
                                  ),
                                  InkWell(
                                    onTap: () => Navigator.push(context, MaterialPageRoute(
                                      builder: (_) => FollowListPage(userId: user!.id, showFollowers: false),
                                    )),
                                    child: _ProfileStat(value: '${stats['following'] ?? 0}', label: 'يتابع'),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: accent, width: 2.5),
                              ),
                              child: CircleAvatar(
                                radius: 43,
                                backgroundColor: accent.withValues(alpha: .22),
                                backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
                                child: avatarUrl == null ? const Icon(Icons.person, size: 43, color: Colors.white) : null,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Material(
                                color: accent,
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: 'تغيير الصورة الشخصية',
                                  onPressed: _editing ? null : _changeAvatar,
                                  icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                                  constraints: const BoxConstraints.tightFor(width: 29, height: 29),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 2),
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: Supabase.instance.client.from('profile_views').select('id')
                        .eq('profile_id', user!.id).order('viewed_at', ascending: false).limit(100),
                      builder: (context, snap) => Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileViewsPage())),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.visibility_outlined, size: 13, color: accent),
                              const SizedBox(width: 4),
                              Text('زيارات الملف الشخصي • ${snap.data?.length ?? 0}',
                                style: const TextStyle(fontSize: 9, color: Colors.white54)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text('@$username', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        if (bio.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(bio, maxLines: 4, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, height: 1.45)),
                        ],
                        if (p['is_private'] == true)
                          const Padding(
                            padding: EdgeInsets.only(top: 5),
                            child: Row(children: [
                              Icon(Icons.lock_outline_rounded, size: 13, color: accent),
                              SizedBox(width: 5),
                              Text('حساب خاص', style: TextStyle(color: accent, fontSize: 11)),
                            ]),
                          ),

                        if (p['verification_status'] == 'pending')
                          const Text('طلب التوثيق قيد مراجعة الإدارة',
                            style: TextStyle(color: accent, fontSize: 11)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _editing ? null : () => _editProfile(p),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              backgroundColor: Colors.white.withValues(alpha: .07),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('تعديل الملف الشخصي'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              try {
                                await SharePlus.instance.share(ShareParams(text: '$displayName (@$username) على VEDORO'));
                              } catch (e) {
                                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذرت مشاركة الملف: $e')));
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              backgroundColor: Colors.white.withValues(alpha: .07),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('مشاركة الملف الشخصي'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FutureBuilder<bool>(
                    future: Supabase.instance.client.from('app_admins').select('user_id')
                      .eq('user_id', user?.id ?? '').maybeSingle().then((row) => row != null),
                    builder: (context, snapshot) => snapshot.data == true
                      ? Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminReviewPage())),
                            icon: const Icon(Icons.admin_panel_settings_outlined, size: 17),
                            label: const Text('مراجعة المنشورات'),
                          ),
                        )
                      : const SizedBox.shrink(),
                  ),
                ],
              );
            },
          ),
          const Divider(height: 1, color: Colors.white12),
          Expanded(
            child: DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  const TabBar(
                    indicatorColor: accent,
                    labelColor: accent,
                    unselectedLabelColor: Colors.white54,
                    tabs: [
                      Tab(icon: Icon(Icons.grid_on_rounded), text: 'المنشورات'),
                      Tab(icon: Icon(Icons.repeat_rounded), text: 'إعادة النشر'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(children: [
                      _ProfilePostList(repostsOnly: false),
                      _ProfilePostList(repostsOnly: true),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AccountCenterPage extends StatefulWidget {
  const AccountCenterPage({super.key, required this.onEditProfile});
  final VoidCallback onEditProfile;
  @override
  State<AccountCenterPage> createState() => _AccountCenterPageState();
}

class _AccountCenterPageState extends State<AccountCenterPage> {
  late Future<Map<String, dynamic>?> _profile;
  @override
  void initState() {
    super.initState();
    final user = Supabase.instance.client.auth.currentUser;
    _profile = user == null
        ? Future.value(null)
        : Supabase.instance.client.from('profiles')
            .select('username, display_name, avatar_path')
            .eq('id', user.id).maybeSingle();
  }

  void _info(String title, String body) {
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title), content: Text(body),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسناً'))],
    ));
  }

  Widget _centerTile({
    required IconData icon, required String title, required String subtitle,
    required VoidCallback onTap,
  }) => ListTile(
    minVerticalPadding: 13,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    leading: Icon(icon, color: accent, size: 27),
    title: Text(title, textAlign: TextAlign.right,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
    subtitle: Text(subtitle, textAlign: TextAlign.right,
      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .58))),
    trailing: const Icon(Icons.chevron_left_rounded, color: Colors.white54, size: 24),
    onTap: onTap,
  );

  Widget _group(List<Widget> children) => Container(
    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: .70),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: accent.withValues(alpha: .24)),
    ),
    child: Column(children: [
      for (var i = 0; i < children.length; i++) ...[
        children[i],
        if (i != children.length - 1)
          Divider(height: 1, indent: 15, endIndent: 15,
            color: Theme.of(context).dividerColor.withValues(alpha: .35)),
      ],
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مركز الحسابات', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'إغلاق',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          const SizedBox(height: 12),
          const Icon(Icons.hub_rounded, color: accent, size: 38),
          const SizedBox(height: 8),
          const Center(child: Text('مركز الحسابات',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 10),
            child: Text(
              'يمكنك إدارة معلومات حسابك وتجربتك وإعدادات الأمان والخصوصية في VEDORO من مكان واحد.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.6,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .72)),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: .45)),
              color: Theme.of(context).colorScheme.surface.withValues(alpha: .65),
            ),
            child: FutureBuilder<Map<String, dynamic>?>(
              future: _profile,
              builder: (context, snapshot) {
                final p = snapshot.data ?? {};
                final username = (p['username'] ?? user?.email?.split('@').first ?? 'مستخدم').toString();
                final displayName = (p['display_name'] ?? username).toString();
                final path = p['avatar_path']?.toString();
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  leading: VedoroAvatar(path: path, radius: 27),
                  title: const Text('الملفات الشخصية والتفاصيل الشخصية',
                    textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text('$displayName  •  @$username\nملف شخصي واحد',
                      textAlign: TextAlign.right, style: const TextStyle(height: 1.5)),
                  ),
                  trailing: const Icon(Icons.chevron_left_rounded, color: Colors.white54),
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => AccountCenterPage(onEditProfile: widget.onEditProfile))),
                );
              },
            ),
          ),
          _group([
            _centerTile(icon: Icons.insights_rounded, title: 'إحصائيات صانع المحتوى',
              subtitle: 'قسم مستقل لمشاهداتك وأداء منشوراتك',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatorAnalyticsPage()))),
          ]),
          _group([
            _centerTile(icon: Icons.shield_outlined, title: 'كلمة السر والأمان',
              subtitle: 'تغيير كلمة المرور ومراجعة جلسة الدخول',
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const AccountSecurityPage()))),
            _centerTile(icon: Icons.hub_outlined, title: 'التجارب المتصلة',
              subtitle: 'إدارة ميزات VEDORO والربط بين خدمات التطبيق',
              onTap: () => _info('التجارب المتصلة',
                'ستظهر هنا الخدمات والتجارب المرتبطة بحساب VEDORO عند توفرها.')),
            _centerTile(icon: Icons.admin_panel_settings_outlined, title: 'المعلومات والأذونات الخاصة بك',
              subtitle: 'مراجعة معلوماتك وأذونات التطبيق',
              onTap: () => _info('المعلومات والأذونات الخاصة بك',
                'يمكنك إدارة أذونات الكاميرا والميكروفون والصور والموقع من إعدادات جهازك.')),
            _centerTile(icon: Icons.campaign_outlined, title: 'تفضيلات الإعلانات',
              subtitle: 'إدارة تفضيلات المحتوى الترويجي داخل VEDORO',
              onTap: () => _info('تفضيلات الإعلانات',
                'لا تتوفر حالياً إعدادات إعلانات مخصصة في VEDORO.')),
            _centerTile(icon: Icons.photo_library_outlined, title: 'معرض الوسائط الخاص بك',
              subtitle: 'إدارة الفيديوهات والمنشورات التي شاركتها',
              onTap: () => _info('معرض الوسائط الخاص بك',
                'يمكنك مشاهدة منشوراتك وفيديوهاتك من تبويب الملف الشخصي.')),
          ]),
          _group([
            _centerTile(icon: Icons.manage_accounts_outlined, title: 'إدارة الحسابات',
              subtitle: 'معلومات الحساب والخصوصية وإعدادات الحساب',
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => SettingsPage(onEditProfile: widget.onEditProfile)))),
          ]),
          const SizedBox(height: 16),
          Center(child: Text('VEDORO',
            style: TextStyle(color: accent.withValues(alpha: .8),
              fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2))),
        ],
      ),
    );
  }
}

class AccountInformationPage extends StatefulWidget {
  const AccountInformationPage({super.key, required this.onEditProfile});
  final VoidCallback onEditProfile;
  @override
  State<AccountInformationPage> createState() => _AccountInformationPageState();
}

class _AccountInformationPageState extends State<AccountInformationPage> {
  final _country = TextEditingController();
  final _birth = TextEditingController();
  String? _gender;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    final meta = Supabase.instance.client.auth.currentUser?.userMetadata ?? {};
    _country.text = (meta['country'] ?? '').toString();
    _birth.text = (meta['birth_date'] ?? '').toString();
    _gender = meta['gender']?.toString();
  }
  @override
  void dispose() { _country.dispose(); _birth.dispose(); super.dispose(); }
  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(data: {
        'country': _country.text.trim(), 'birth_date': _birth.text.trim(), 'gender': _gender,
      }));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ معلومات الحساب')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
    } finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final email = user?.email ?? '—';
    return Scaffold(appBar: AppBar(title: const Text('معلومات الحساب')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Card(child: ListTile(leading: const Icon(Icons.mail_outline, color: accent), title: const Text('البريد الإلكتروني'), subtitle: Text(email), trailing: const Icon(Icons.verified_user_outlined))),
        Card(child: ListTile(leading: const Icon(Icons.person_outline, color: accent), title: const Text('الملف الشخصي'), subtitle: const Text('اسم المستخدم والاسم الظاهر والصورة والنبذة'), trailing: const Icon(Icons.chevron_left), onTap: widget.onEditProfile)),
        const SizedBox(height: 12),
        TextField(controller: _country, decoration: const InputDecoration(labelText: 'البلد', prefixIcon: Icon(Icons.public))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(value: _gender, decoration: const InputDecoration(labelText: 'الجنس', prefixIcon: Icon(Icons.person)),
          items: const [DropdownMenuItem(value: 'male', child: Text('ذكر')), DropdownMenuItem(value: 'female', child: Text('أنثى')), DropdownMenuItem(value: 'prefer_not_to_say', child: Text('أفضل عدم الإفصاح'))],
          onChanged: (v) => setState(() => _gender = v)),
        const SizedBox(height: 12),
        TextField(controller: _birth, readOnly: true, decoration: const InputDecoration(labelText: 'تاريخ الميلاد', prefixIcon: Icon(Icons.calendar_month)),
          onTap: () async { final d = await showDatePicker(context: context, initialDate: DateTime(2000,1,1), firstDate: DateTime(1900), lastDate: DateTime.now()); if (d != null) _birth.text = '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}'; setState(() {}); }),
        const SizedBox(height: 20),
        FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ معلومات الحساب')),
        const SizedBox(height: 12),
        const Text('ملاحظة: البلد والجنس وتاريخ الميلاد معلومات اختيارية، ويمكن تركها فارغة.', style: TextStyle(color: Colors.grey)),
      ]));
  }
}

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key});
  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}
class _AccountSecurityPageState extends State<AccountSecurityPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  @override
  void dispose() { _password.dispose(); _confirm.dispose(); super.dispose(); }
  Future<void> _changePassword() async {
    if (_password.text.length < 8) { _message('كلمة المرور يجب أن تكون 8 أحرف على الأقل'); return; }
    if (_password.text != _confirm.text) { _message('كلمتا المرور غير متطابقتين'); return; }
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: _password.text));
      _password.clear(); _confirm.clear();
      _message('تم تغيير كلمة المرور بنجاح');
    } catch (e) { _message('تعذر تغيير كلمة المرور: $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  void _message(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }
  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    final session = auth.currentSession;
    return Scaffold(appBar: AppBar(title: const Text('كلمة المرور وتسجيل الدخول')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        const Text('تغيير كلمة المرور', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة', prefixIcon: Icon(Icons.lock_outline))),
        const SizedBox(height: 12),
        TextField(controller: _confirm, obscureText: true, decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور', prefixIcon: Icon(Icons.lock_reset))),
        const SizedBox(height: 14),
        FilledButton(onPressed: _busy ? null : _changePassword, child: Text(_busy ? 'جارٍ التحديث...' : 'تحديث كلمة المرور')),
        const SizedBox(height: 28),
        const Text('الجلسات النشطة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Card(child: ListTile(leading: const Icon(Icons.phone_android, color: accent), title: const Text('هذا الجهاز - الجلسة الحالية'),
          subtitle: Text('البريد: ${user?.email ?? '—'}\nآخر تسجيل دخول: ${user?.lastSignInAt ?? 'غير متوفر'}\nانتهاء الجلسة: ${session?.expiresAt == null ? 'غير محدد' : DateTime.fromMillisecondsSinceEpoch(session!.expiresAt! * 1000).toLocal()}'),
          isThreeLine: true, trailing: const Icon(Icons.verified, color: Colors.green))),
        const Text('يعرض التطبيق الجلسة الحالية فقط. إدارة الجلسات على الأجهزة الأخرى تحتاج خدمة إدارية آمنة من الخادم، لذلك لم نعرض بيانات غير متاحة أو نوهمك بإمكانية إنهائها.', style: TextStyle(color: Colors.grey, height: 1.5)),
        const SizedBox(height: 20),
        OutlinedButton.icon(onPressed: () async {
          final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('تسجيل الخروج من هذا الجهاز؟'), actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تسجيل الخروج')),
          ]));
          if (yes == true) await auth.signOut();
        }, icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج من هذا الجهاز')),
      ]));
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.onEditProfile});
  final VoidCallback onEditProfile;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _loading = true;
  bool _saving = false;
  bool _isPrivate = false;
  bool _hideFollowers = false;
  bool _hideFollowing = false;
  bool _hideLikes = false;
  String _commentsPermission = 'everyone';
  String _messagesPermission = 'everyone';
  String _storyDefaultAudience = 'followers';
  String _mentionsPermission = 'everyone';
  bool _showActivityStatus = true;
  bool _showLastSeen = true;
  bool _showProfileViews = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPrivacy();
  }

  Future<void> _loadPrivacy() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return;
      final row = await Supabase.instance.client.from('profiles')
          .select('is_private, hide_followers, hide_following, hide_likes, comments_permission, messages_permission, story_default_audience, mentions_permission, show_activity_status, show_last_seen').eq('id', uid).maybeSingle();
      if (mounted) setState(() { _isPrivate = row?['is_private'] == true; _hideFollowers = row?['hide_followers'] == true; _hideFollowing = row?['hide_following'] == true; _hideLikes = row?['hide_likes'] == true; _commentsPermission = (row?['comments_permission'] ?? 'everyone').toString(); _messagesPermission = (row?['messages_permission'] ?? 'everyone').toString(); _storyDefaultAudience = (row?['story_default_audience'] ?? 'followers').toString(); _mentionsPermission = (row?['mentions_permission'] ?? 'everyone').toString(); _showActivityStatus = row?['show_activity_status'] != false; _showLastSeen = row?['show_last_seen'] != false; _showProfileViews = row?['show_profile_views'] != false; });
    } catch (_) {
      if (mounted) _showMessage('تعذر تحميل إعداد الخصوصية');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setPrivate(bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({
        'is_private': value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', uid);
      if (mounted) {
        setState(() => _isPrivate = value);
        _showMessage(value
          ? 'تم حفظ اختيار الحساب الخاص'
          : 'تم حفظ اختيار الحساب العام');
      }
    } catch (e) {
      if (mounted) _showMessage('تعذر حفظ الإعداد: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setFollowVisibility({bool? followers, bool? following}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      final values = <String, dynamic>{};
      if (followers != null) values['hide_followers'] = followers;
      if (following != null) values['hide_following'] = following;
      await Supabase.instance.client.from('profiles').update(values).eq('id', uid);
      if (!mounted) return;
      setState(() { if (followers != null) _hideFollowers = followers; if (following != null) _hideFollowing = following; });
      _showMessage('تم حفظ إعدادات إخفاء القوائم');
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setPrivacyOption(String column, String value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({column: value}).eq('id', uid);
      if (!mounted) return;
      setState(() {
        if (column == 'comments_permission') _commentsPermission = value;
        if (column == 'messages_permission') _messagesPermission = value;
        if (column == 'story_default_audience') _storyDefaultAudience = value;
        if (column == 'mentions_permission') _mentionsPermission = value;
      });
      _showMessage('تم حفظ إعداد الخصوصية');
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setPresencePrivacy(String column, bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({column: value}).eq('id', uid);
      if (mounted) {
        setState(() { if (column == 'show_activity_status') _showActivityStatus = value; if (column == 'show_last_seen') _showLastSeen = value; });
        _showMessage('تم حفظ إعداد الظهور');
      }
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setProfileViews(bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({'show_profile_views': value}).eq('id', uid);
      if (mounted) { setState(() => _showProfileViews = value); _showMessage(value ? 'تم تشغيل سجل زيارات الملف الشخصي' : 'تم إيقاف سجل زيارات الملف الشخصي'); }
    } catch (e) { if (mounted) _showMessage('تعذر حفظ إعداد الزيارات: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setHideLikes(bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({'hide_likes': value}).eq('id', uid);
      if (mounted) { setState(() => _hideLikes = value); _showMessage('تم حفظ إعداد الإعجابات'); }
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  void _choosePrivacyOption(String title, String column, String current, List<MapEntry<String,String>> options) {
    showModalBottomSheet<void>(
      context: context, showDragHandle: true,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17))),
        ...options.map((option) => RadioListTile<String>(
          value: option.key, groupValue: current, title: Text(option.value),
          onChanged: (value) { if (value != null) { Navigator.pop(ctx); _setPrivacyOption(column, value); } },
        )),
        const SizedBox(height: 8),
      ])),
    );
  }

  Future<void> _chooseTheme(ThemeMode mode) async {
    appThemeMode.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vedoro_theme', mode == ThemeMode.light ? 'light' : 'dark');
  }

  Future<void> _chooseLanguage(Locale locale) async {
    appLocale.value = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vedoro_language', locale.languageCode);
  }

  void _showThemePicker() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(appTextForLanguage(appLocale.value.languageCode, 'theme'), style: const TextStyle(fontWeight: FontWeight.bold))),
          RadioListTile<ThemeMode>(
            value: ThemeMode.dark,
            groupValue: appThemeMode.value,
            title: Text(appText(context, 'dark')),
            secondary: const Icon(Icons.dark_mode_outlined),
            onChanged: (value) { if (value != null) { _chooseTheme(value); Navigator.pop(sheetContext); } },
          ),
          RadioListTile<ThemeMode>(
            value: ThemeMode.light,
            groupValue: appThemeMode.value,
            title: Text(appText(context, 'light')),
            secondary: const Icon(Icons.light_mode_outlined),
            onChanged: (value) { if (value != null) { _chooseTheme(value); Navigator.pop(sheetContext); } },
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }

  void _showLanguagePicker() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(appText(context, 'language'), style: const TextStyle(fontWeight: FontWeight.bold))),
            ...supportedAppLanguages.entries.map((entry) => RadioListTile<Locale>(
              value: entry.key,
              groupValue: appLocale.value,
              title: Text(entry.value),
              onChanged: (value) { if (value != null) { _chooseLanguage(value); Navigator.pop(sheetContext); } },
            )),
          ],
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openInfo(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surface,
        title: Text(title),
        content: Text(message, style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface.withValues(alpha: .75), height: 1.5)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسناً'))],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
    child: Align(alignment: Alignment.centerRight, child: Text(
      title, style: const TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.bold),
    )),
  );

  Widget _settingTile({
    required IconData icon, required String title, required String subtitle,
    required VoidCallback onTap, Color? iconColor, Widget? trailing,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
    leading: Container(
      width: 42, height: 42,
      decoration: BoxDecoration(color: (iconColor ?? accent).withValues(alpha: .13), borderRadius: BorderRadius.circular(14)),
      child: Icon(icon, color: iconColor ?? accent),
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
    subtitle: Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .58), fontSize: 11)),
    trailing: trailing ?? const Icon(Icons.chevron_left_rounded, color: Colors.white38),
  );

  bool _matches(String value) => _searchQuery.trim().isEmpty ||
      value.toLowerCase().contains(_searchQuery.trim().toLowerCase());

  Widget _settingsGroup(String title, List<Widget> children) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 15, 14, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(5, 0, 5, 8),
          child: Text(title, style: const TextStyle(
            color: accent, fontSize: 13, fontWeight: FontWeight.bold)),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface.withValues(alpha: .72),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: .35)),
          ),
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i != children.length - 1)
                Divider(height: 1, indent: 54, endIndent: 14,
                  color: Theme.of(context).dividerColor.withValues(alpha: .35)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _privacySwitch({
    required IconData icon, required String title, required String subtitle,
    required bool value, required ValueChanged<bool>? onChanged,
  }) => SwitchListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
    secondary: Icon(icon, color: accent, size: 23),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
    subtitle: Text(subtitle, style: TextStyle(
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .58), fontSize: 11)),
    value: value, onChanged: onChanged, activeColor: accent,
  );

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final account = <Widget>[
      if (_matches('مركز الحساب معلومات الحساب البريد الإلكتروني الملف الشخصي'))
        _settingTile(
          icon: Icons.person_outline_rounded, title: 'مركز الحساب',
          subtitle: user?.email ?? 'معلوماتك الشخصية وإدارة حسابك',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => AccountInformationPage(onEditProfile: widget.onEditProfile))),
        ),
      if (_matches('كلمة المرور الأمان تسجيل الدخول'))
        _settingTile(
          icon: Icons.lock_outline_rounded, title: 'كلمة المرور والأمان',
          subtitle: 'تغيير كلمة المرور ومراجعة الجلسة الحالية',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => const AccountSecurityPage())),
        ),
      if (_matches('الحسابات المحظورة الحظر'))
        _settingTile(
          icon: Icons.block_rounded, title: 'الحسابات المحظورة',
          subtitle: 'عرض الحسابات التي حظرتها وإلغاء الحظر',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => const BlockedAccountsPage())),
        ),
    ];
    final experience = <Widget>[
      if (_matches('المظهر الوضع الداكن النهاري'))
        _settingTile(
          icon: Icons.palette_outlined, title: 'المظهر',
          subtitle: appText(context, appThemeMode.value == ThemeMode.dark ? 'dark_enabled' : 'light_enabled'),
          trailing: Icon(appThemeMode.value == ThemeMode.dark ? Icons.dark_mode : Icons.light_mode, color: accent),
          onTap: _showThemePicker),
      if (_matches('اللغة اللغات'))
        _settingTile(
          icon: Icons.language_rounded, title: 'اللغة',
          subtitle: supportedAppLanguages[appLocale.value] ?? appText(context, 'language_ar'),
          onTap: _showLanguagePicker),
    ];
    final privacy = <Widget>[
      if (_matches('الحساب الخاص الخصوصية'))
        _privacySwitch(icon: Icons.lock_person_outlined, title: 'الحساب الخاص',
          subtitle: _loading ? 'جارٍ تحميل الإعداد...' : (_isPrivate ? 'حسابك خاص' : 'حسابك عام'),
          value: _isPrivate, onChanged: _loading || _saving ? null : _setPrivate),
      if (_matches('إخفاء المتابعين'))
        _privacySwitch(icon: Icons.visibility_off_outlined, title: 'إخفاء قائمة المتابعين',
          subtitle: 'منع الآخرين من رؤية الأشخاص الذين يتابعونك',
          value: _hideFollowers, onChanged: _loading || _saving ? null : (v) => _setFollowVisibility(followers: v)),
      if (_matches('إخفاء الذين أتابعهم'))
        _privacySwitch(icon: Icons.person_off_outlined, title: 'إخفاء قائمة الذين أتابعهم',
          subtitle: 'منع الآخرين من رؤية الحسابات التي تتابعها',
          value: _hideFollowing, onChanged: _loading || _saving ? null : (v) => _setFollowVisibility(following: v)),
      if (_matches('إخفاء الإعجابات'))
        _privacySwitch(icon: Icons.favorite_border_rounded, title: 'إخفاء إعجاباتك',
          subtitle: 'إخفاء نشاط الإعجاب عن المستخدمين الآخرين',
          value: _hideLikes, onChanged: _loading || _saving ? null : _setHideLikes),
      if (_matches('التعليقات'))
        _settingTile(icon: Icons.mode_comment_outlined, title: 'من يستطيع التعليق؟',
          subtitle: {'everyone':'الجميع','followers':'المتابعون فقط','none':'لا أحد'}[_commentsPermission]!,
          onTap: () => _choosePrivacyOption('صلاحية التعليقات', 'comments_permission', _commentsPermission, const [
            MapEntry('everyone','الجميع'), MapEntry('followers','المتابعون فقط'), MapEntry('none','لا أحد')])),
      if (_matches('الكلمات المخفية إخفاء الكلمات'))
        _settingTile(icon: Icons.filter_alt_outlined, title: 'الكلمات المخفية', subtitle: 'إخفاء التعليقات التي تحتوي كلمات تختارها', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HiddenWordsPage()))),
      if (_matches('الكلمات المخفية إخفاء الكلمات'))
        _settingTile(icon: Icons.filter_alt_outlined, title: 'الكلمات المخفية', subtitle: 'إخفاء التعليقات التي تحتوي كلمات تختارها', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HiddenWordsPage()))),
      if (_matches('الرسائل مراسلتك'))
        _settingTile(icon: Icons.mail_outline_rounded, title: 'من يستطيع مراسلتك؟',
          subtitle: {'everyone':'الجميع','following':'الحسابات التي تتابعها فقط','none':'لا أحد'}[_messagesPermission]!,
          onTap: () => _choosePrivacyOption('صلاحية الرسائل', 'messages_permission', _messagesPermission, const [
            MapEntry('everyone','الجميع'), MapEntry('following','الحسابات التي تتابعها فقط'), MapEntry('none','لا أحد')])),
      if (_matches('القصص الجمهور الافتراضي'))
        _settingTile(icon: Icons.auto_awesome_motion_outlined, title: 'الجمهور الافتراضي للقصص',
          subtitle: _storyDefaultAudience == 'close_friends' ? 'الأصدقاء المقرّبون' : 'المتابعون',
          onTap: () => _choosePrivacyOption('الجمهور الافتراضي للقصص', 'story_default_audience', _storyDefaultAudience, const [
            MapEntry('followers','المتابعون'), MapEntry('close_friends','الأصدقاء المقرّبون')])),
      if (_matches('إخفاء قصصي'))
        _settingTile(icon: Icons.visibility_off_outlined, title: 'إخفاء قصصي عن أشخاص',
          subtitle: 'تحديد الأشخاص الذين لا يشاهدون قصصك',
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoryHiddenUsersPage()))),
      if (_matches('الإشارات'))
        _settingTile(icon: Icons.alternate_email_rounded, title: 'من يستطيع الإشارة إليك؟',
          subtitle: {'everyone':'الجميع','followers':'المتابعون فقط','none':'لا أحد'}[_mentionsPermission]!,
          onTap: () => _choosePrivacyOption('صلاحية الإشارات', 'mentions_permission', _mentionsPermission, const [
            MapEntry('everyone','الجميع'), MapEntry('followers','المتابعون فقط'), MapEntry('none','لا أحد')])),
      if (_matches('حالة النشاط نشط'))
        _privacySwitch(icon: Icons.circle, title: 'إظهار حالة النشاط',
          subtitle: 'السماح للآخرين بمعرفة أنك نشط',
          value: _showActivityStatus, onChanged: _loading || _saving ? null : (v) => _setPresencePrivacy('show_activity_status', v)),
      if (_matches('آخر ظهور'))
        _privacySwitch(icon: Icons.access_time_rounded, title: 'إظهار آخر ظهور',
          subtitle: 'السماح بعرض آخر وقت نشاط لك',
          value: _showLastSeen, onChanged: _loading || _saving ? null : (v) => _setPresencePrivacy('show_last_seen', v)),
      if (_matches('زيارات الملف الشخصي سجل الزيارات'))
        _privacySwitch(icon: Icons.visibility_outlined, title: 'سجل زيارات الملف الشخصي',
          subtitle: 'السماح بتسجيل زياراتك وإظهار من زار ملفك، ويمكنك إيقافه بأي وقت',
          value: _showProfileViews, onChanged: _loading || _saving ? null : _setProfileViews),
    ];
    final about = <Widget>[
      if (_matches('حول التطبيق عن vedoro'))
        _settingTile(icon: Icons.info_outline_rounded, title: 'حول VEDORO',
          subtitle: 'منصتك الاجتماعية للفيديوهات والقصص والرسائل',
          onTap: () => _openInfo('VEDORO', 'مجتمع يجمع الفيديوهات القصيرة والقصص والرسائل في تجربة واحدة.')),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0, centerTitle: false,
        title: const Text('الإعدادات',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: TextField(
              textAlign: TextAlign.right,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'بحث في الإعدادات',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .55),
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 2),
            child: Row(children: [
              const Icon(Icons.play_circle_fill_rounded, color: accent, size: 27),
              const SizedBox(width: 8),
              const Text('VEDORO', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1)),
              const Spacer(),
              Text('حسابك وتجربتك', style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .55), fontSize: 12)),
            ]),
          ),
          _settingsGroup('حسابك', account),
          _settingsGroup('طريقة استخدام VEDORO', experience),
          _settingsGroup('الخصوصية', privacy),
          _settingsGroup('معلومات التطبيق', about),
          if (_matches('تسجيل الخروج خروج logout'))
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 20, 14, 8),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: BorderSide(color: Colors.redAccent.withValues(alpha: .65)),
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                icon: const Icon(Icons.logout_rounded), label: const Text('تسجيل الخروج'),
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      title: const Text('تسجيل الخروج؟'),
                      content: const Text('هل تريد تسجيل الخروج من حساب VEDORO؟'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                        TextButton(onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('خروج', style: TextStyle(color: Colors.redAccent))),
                      ]));
                  if (confirm == true) await Supabase.instance.client.auth.signOut();
                }),
            ),
          if (_searchQuery.isNotEmpty && account.isEmpty && experience.isEmpty && privacy.isEmpty && about.isEmpty)
            const Padding(padding: EdgeInsets.all(32),
              child: Center(child: Text('ما لقينا إعداد بهذا الاسم'))),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class StoryHiddenUsersPage extends StatefulWidget {
  const StoryHiddenUsersPage({super.key});
  @override
  State<StoryHiddenUsersPage> createState() => _StoryHiddenUsersPageState();
}
class _StoryHiddenUsersPageState extends State<StoryHiddenUsersPage> {
  bool _loading = true;
  final Set<String> _hidden = {};
  List<Map<String,dynamic>> _people = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final client=Supabase.instance.client; final uid=client.auth.currentUser!.id;
      final following=await client.from('follows').select('followed_id').eq('follower_id',uid);
      final ids=following.map((x)=>x['followed_id'].toString()).toList();
      if(ids.isNotEmpty) {
        final profiles=await client.from('profiles').select('id,username,display_name,avatar_path').inFilter('id',ids).order('username');
        _people=profiles.map((x)=>Map<String,dynamic>.from(x)).toList();
      }
      final rows=await client.from('story_hidden_users').select('hidden_user_id').eq('owner_id',uid);
      _hidden.addAll(rows.map((x)=>x['hidden_user_id'].toString()));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تحميل القائمة: $e'))); }
    finally { if(mounted) setState(()=>_loading=false); }
  }
  Future<void> _toggle(String id,bool value) async {
    final client=Supabase.instance.client; final uid=client.auth.currentUser!.id;
    try {
      if(value) await client.from('story_hidden_users').upsert({'owner_id':uid,'hidden_user_id':id});
      else await client.from('story_hidden_users').delete().eq('owner_id',uid).eq('hidden_user_id',id);
      if(mounted) setState(()=>value?_hidden.add(id):_hidden.remove(id));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تحديث القائمة: $e'))); }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('إخفاء قصصي عن أشخاص')),
    body:_loading?const Center(child:CircularProgressIndicator(color:accent)):
      _people.isEmpty?const Center(child:Text('تابع حسابات أولاً حتى تتمكن من تحديد من تخفي عنه قصصك')):
      ListView(children:[
        const Padding(padding:EdgeInsets.all(16),child:Text('الأشخاص المحددون هنا لن يتمكنوا من مشاهدة قصصك الجديدة أو المميزة.',style:TextStyle(color:Colors.grey))),
        ..._people.map((p){
          final id=p['id'].toString(); final name=(p['display_name']??p['username']??'مستخدم').toString();
          return SwitchListTile(
            secondary:const CircleAvatar(child:Icon(Icons.person_outline)),
            title:Text(name),subtitle:Text('@${p['username']??''}'),
            value:_hidden.contains(id),onChanged:(v)=>_toggle(id,v),
          );
        }),
      ]),
  );
}

class FollowListPage extends StatefulWidget {
  const FollowListPage({super.key, required this.userId, required this.showFollowers});
  final String userId;
  final bool showFollowers;
  @override
  State<FollowListPage> createState() => _FollowListPageState();
}
class _FollowListPageState extends State<FollowListPage> {
  late Future<List<Map<String, dynamic>>> _future;
  bool _hidden = false;
  @override
  void initState() { super.initState(); _future = _load(); }
  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final me = client.auth.currentUser?.id;
    final target = await client.from('profiles').select('hide_followers, hide_following')
      .eq('id', widget.userId).maybeSingle();
    final hiddenField = widget.showFollowers ? 'hide_followers' : 'hide_following';
    _hidden = me != widget.userId && target != null && target[hiddenField] == true;
    if (_hidden) return [];
    final rows = widget.showFollowers
      ? await client.from('follows').select('follower_id').eq('followed_id', widget.userId)
      : await client.from('follows').select('followed_id').eq('follower_id', widget.userId);
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => (widget.showFollowers ? r['follower_id'] : r['followed_id']).toString()).toList();
    final profiles = await client.from('profiles').select('id, username, display_name, avatar_path').inFilter('id', ids);
    return profiles.map((p) => Map<String,dynamic>.from(p)).toList();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.showFollowers ? 'المتابعون' : 'يتابع')),
    body: FutureBuilder<List<Map<String,dynamic>>>(future: _future, builder: (context,snapshot) {
      if(snapshot.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator(color:accent));
      if(snapshot.hasError) return Center(child:Text('تعذر تحميل القائمة: ${snapshot.error}'));
      if(_hidden) return const Center(child:Text('صاحب الحساب أخفى هذه القائمة'));
      final rows=snapshot.data ?? [];
      if(rows.isEmpty) return const Center(child:Text('لا توجد حسابات لعرضها حالياً'));
      return ListView.builder(itemCount:rows.length,itemBuilder:(context,i) {
        final p=rows[i]; final name=(p['display_name'] ?? p['username'] ?? 'مستخدم').toString();
        return ListTile(leading: const CircleAvatar(child:Icon(Icons.person_outline)), title:Text(name), subtitle:Text('@${p['username'] ?? ''}'));
      });
    }),
  );
}

class FollowRequestsPage extends StatefulWidget {
  const FollowRequestsPage({super.key});
  @override
  State<FollowRequestsPage> createState() => _FollowRequestsPageState();
}

class _FollowRequestsPageState extends State<FollowRequestsPage> {
  late Future<List<Map<String, dynamic>>> _requests;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _requests = _loadRequests();
  }

  Future<List<Map<String, dynamic>>> _loadRequests() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final rows = await client.from('follow_requests')
        .select('id, requester_id, created_at')
        .eq('target_id', uid).eq('status', 'pending')
        .order('created_at', ascending: false);
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => r['requester_id'].toString()).toList();
    final profiles = await client.from('profiles')
        .select('id, username, display_name, avatar_path')
        .inFilter('id', ids);
    final byId = {for (final p in profiles) p['id'].toString(): p};
    return rows.map((r) => <String, dynamic>{
      'id': r['id'].toString(),
      'requester_id': r['requester_id'].toString(),
      'profile': byId[r['requester_id'].toString()],
    }).toList();
  }

  Future<void> _respond(Map<String, dynamic> request, bool accept) async {
    final id = request['id'].toString();
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await Supabase.instance.client.rpc('respond_to_follow_request', params: {
        'p_request_id': id, 'p_accept': accept,
      });
      if (!mounted) return;
      setState(() => _requests = _loadRequests());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accept ? 'تم قبول طلب المتابعة' : 'تم رفض طلب المتابعة'),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذرت معالجة الطلب: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('طلبات المتابعة'),
      actions: [IconButton(
        tooltip: 'تحديث',
        onPressed: () => setState(() => _requests = _loadRequests()),
        icon: const Icon(Icons.refresh),
      )],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _requests,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) return Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('تعذر تحميل الطلبات: ${snapshot.error}', textAlign: TextAlign.center),
        ));
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_add_alt_1_outlined, size: 56, color: accent),
            SizedBox(height: 12),
            Text('ما عندك طلبات متابعة حالياً'),
            SizedBox(height: 6),
            Text('طلبات الحسابات الخاصة راح تظهر هنا', style: TextStyle(color: Colors.white54)),
          ],
        ));
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white12),
          itemBuilder: (context, index) {
            final item = rows[index];
            final profile = item['profile'] as Map<String, dynamic>?;
            final username = (profile?['username'] ?? 'user').toString();
            final displayName = (profile?['display_name'] ?? username).toString();
            final busy = _busy.contains(item['id'].toString());
            return ListTile(
              leading: VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 23),
              title: Text(displayName),
              subtitle: Text('@$username', style: const TextStyle(color: Colors.white54)),
              trailing: busy ? const SizedBox(
                width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: accent),
              ) : Wrap(spacing: 2, children: [
                IconButton(
                  tooltip: 'قبول',
                  onPressed: () => _respond(item, true),
                  icon: const Icon(Icons.check_circle, color: Colors.greenAccent),
                ),
                IconButton(
                  tooltip: 'رفض',
                  onPressed: () => _respond(item, false),
                  icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent),
                ),
              ]),
            );
          },
        );
      },
    ),
  );
}

class HiddenWordsPage extends StatefulWidget {
  const HiddenWordsPage({super.key});
  @override
  State<HiddenWordsPage> createState() => _HiddenWordsPageState();
}
class _HiddenWordsPageState extends State<HiddenWordsPage> {
  final _controller = TextEditingController();
  bool _busy = false;
  late Future<List<Map<String, dynamic>>> _words;
  @override
  void initState() { super.initState(); _words = _load(); }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  Future<List<Map<String, dynamic>>> _load() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final rows = await Supabase.instance.client.from('hidden_words').select('id,word,created_at').eq('user_id', uid).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }
  Future<void> _add() async {
    final word = _controller.text.trim();
    if (word.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      await Supabase.instance.client.from('hidden_words').insert({'user_id': uid, 'word': word});
      _controller.clear();
      if (mounted) setState(() => _words = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().contains('23505') ? 'هذه الكلمة موجودة بالفعل.' : 'تعذر إضافة الكلمة: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _remove(String id) async {
    try {
      await Supabase.instance.client.from('hidden_words').delete().eq('id', id);
      if (mounted) setState(() => _words = _load());
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حذف الكلمة: $e'))); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الكلمات المخفية')),
    body: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      const Text('أي تعليق يحتوي إحدى هذه الكلمات سيُخفى عنك في قائمة التعليقات. هذا الإعداد يؤثر على حسابك فقط.'),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: TextField(controller: _controller, maxLength: 60, decoration: const InputDecoration(hintText: 'أضف كلمة أو عبارة', counterText: ''))),
        IconButton(onPressed: _busy ? null : _add, icon: const Icon(Icons.add_circle, color: accent)),
      ]),
      const SizedBox(height: 8),
      Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(future: _words, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الكلمات: ${snapshot.error}'));
        final items = snapshot.data ?? [];
        if (items.isEmpty) return const Center(child: Text('لم تضف كلمات مخفية بعد.'));
        return ListView(children: items.map((item) => ListTile(
          leading: const Icon(Icons.visibility_off_outlined, color: accent),
          title: Text(item['word'].toString()),
          trailing: IconButton(onPressed: () => _remove(item['id'].toString()), icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
        )).toList());
      })),
    ])),
  );
}

class BlockedAccountsPage extends StatefulWidget {
  const BlockedAccountsPage({super.key});
  @override
  State<BlockedAccountsPage> createState() => _BlockedAccountsPageState();
}

class _BlockedAccountsPageState extends State<BlockedAccountsPage> {
  late Future<List<Map<String, dynamic>>> _blocked;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _blocked = _loadBlocked();
  }

  Future<List<Map<String, dynamic>>> _loadBlocked() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final rows = await client.from('user_blocks')
        .select('blocked_id, created_at')
        .eq('blocker_id', uid)
        .order('created_at', ascending: false);
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => r['blocked_id'].toString()).toList();
    final profiles = await client.from('profiles')
        .select('id, username, display_name, avatar_path')
        .inFilter('id', ids);
    final byId = {for (final p in profiles) p['id'].toString(): p};
    return rows.map((r) {
      final profile = byId[r['blocked_id'].toString()];
      return <String, dynamic>{
        'id': r['blocked_id'].toString(),
        'created_at': r['created_at'],
        'profile': profile,
      };
    }).toList();
  }

  Future<void> _unblock(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    if (_busy.contains(id)) return;
    final profile = item['profile'] as Map<String, dynamic>?;
    final name = (profile?['username'] ?? 'هذا الحساب').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الحظر؟'),
        content: Text('تريد ترفع الحظر عن @$name؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إلغاء الحظر')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy.add(id));
    try {
      await Supabase.instance.client.from('user_blocks')
          .delete()
          .eq('blocker_id', Supabase.instance.client.auth.currentUser!.id)
          .eq('blocked_id', id);
      if (!mounted) return;
      setState(() => _blocked = _loadBlocked());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء الحظر')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إلغاء الحظر: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('الحسابات المحظورة'),
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: () => setState(() => _blocked = _loadBlocked()),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _blocked,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('تعذر تحميل الحسابات المحظورة: ${snapshot.error}', textAlign: TextAlign.center),
          ));
        }
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) {
          return const Center(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_user_outlined, size: 56, color: accent),
              SizedBox(height: 12),
              Text('ما عندك حسابات محظورة'),
              SizedBox(height: 6),
              Text('الحسابات التي تحظرها راح تظهر هنا', style: TextStyle(color: Colors.white54)),
            ],
          ));
        }
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white12),
          itemBuilder: (context, index) {
            final item = rows[index];
            final profile = item['profile'] as Map<String, dynamic>?;
            final username = (profile?['username'] ?? 'user').toString();
            final displayName = (profile?['display_name'] ?? username).toString();
            return ListTile(
              leading: VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 22),
              title: Text('@$username'),
              subtitle: Text(displayName),
              trailing: TextButton(
                onPressed: _busy.contains(item['id']) ? null : () => _unblock(item),
                child: _busy.contains(item['id'])
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('إلغاء الحظر'),
              ),
            );
          },
        );
      },
    ),
  );
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final Stream<List<Map<String, dynamic>>> _notifications;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    _notifications = client.from('notifications')
        .stream(primaryKey: ['id'])
        .eq('recipient_id', uid)
        .order('created_at', ascending: false);
  }

  IconData _icon(String type) => switch (type) {
    'follow' => Icons.person_add_alt_1,
    'follow_request' => Icons.person_add_alt_rounded,
    'follow_accepted' => Icons.verified_user_rounded,
    'follow_rejected' => Icons.person_remove_alt_1_rounded,
    'like' => Icons.favorite,
    'comment' => Icons.mode_comment_outlined,
    'security' => Icons.shield_outlined,
    _ => Icons.notifications,
  };

  Color _iconColor(String type) => switch (type) {
    'follow_request' => accent,
    'follow_accepted' => Colors.greenAccent,
    'follow_rejected' => Colors.redAccent,
    'like' => Colors.pinkAccent,
    'security' => Colors.orangeAccent,
    _ => accent,
  };

  Future<void> _markRead(String id) async {
    await Supabase.instance.client.from('notifications')
        .update({'is_read': true}).eq('id', id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('الإشعارات'),
      actions: [
        TextButton.icon(
          onPressed: () async {
            final uid = Supabase.instance.client.auth.currentUser?.id;
            if (uid == null) return;
            await Supabase.instance.client.from('notifications')
              .update({'is_read': true}).eq('recipient_id', uid).eq('is_read', false);
          },
          icon: const Icon(Icons.done_all, size: 18),
          label: const Text('قراءة الكل'),
        ),
      ],
    ),
    body: StreamBuilder<List<Map<String, dynamic>>>(
      stream: _notifications,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الإشعارات: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: accent));
        final rows = snapshot.data!;
        if (rows.isEmpty) return Center(child: Text(appTranslateText(appLocale.value.languageCode, 'ما عندك إشعارات حالياً 💜')));
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white12),
          itemBuilder: (context, index) {
            final row = rows[index];
            final type = (row['type'] ?? '').toString();
            final read = row['is_read'] == true;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: accent.withValues(alpha: .18),
                child: Icon(_icon(type), color: _iconColor(type)),
              ),
              title: Text(row['message']?.toString() ?? 'لديك إشعار جديد'),
              subtitle: Text(row['created_at']?.toString().replaceFirst('T', ' ').split('.').first ?? ''),
              trailing: type == 'follow'
                ? TextButton(onPressed: () async {
                    final actor = row['actor_id']?.toString();
                    final me = Supabase.instance.client.auth.currentUser?.id;
                    if (actor == null || me == null || actor == me) return;
                    try {
                      final existing = await Supabase.instance.client.from('follows').select('follower_id')
                        .eq('follower_id', me).eq('followed_id', actor).maybeSingle();
                      if (existing == null) await Supabase.instance.client.from('follows').insert({'follower_id': me, 'followed_id': actor});
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت متابعة هذا المستخدم')));
                    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذرت المتابعة: $e'))); }
                  }, child: const Text('متابعة بالمثل'))
                : (read ? null : Container(width: 9, height: 9, decoration: const BoxDecoration(color: accent, shape: BoxShape.circle))),
              tileColor: read ? null : accent.withValues(alpha: .06),
              onTap: () async {
                await _markRead(row['id'].toString());
                if (!mounted) return;
                if (type == 'follow_request') {
                  await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const FollowRequestsPage(),
                  ));
                  return;
                }
                if (row['post_id'] != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تمت قراءة الإشعار')),
                  );
                }
              },
            );
          },
        );
      },
    ),
  );
}

class _ProfilePostList extends StatelessWidget {
  const _ProfilePostList({required this.repostsOnly});
  final bool repostsOnly;

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    if (repostsOnly) {
      final reposts = await client.from('post_reposts').select('created_at, posts(id, caption, media_path, author_id)')
        .eq('user_id', uid).order('created_at', ascending: false);
      return reposts.where((x) => x['posts'] != null).map((x) => Map<String, dynamic>.from(x['posts'] as Map)).toList();
    }
    final rows = await client.from('posts').select('id, caption, media_path, author_id')
      .eq('author_id', uid).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _load(),
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
      if (snap.hasError) return Center(child: Text('تعذر تحميل القائمة: ${snap.error}'));
      final rows = snap.data ?? [];
      if (rows.isEmpty) return Center(child: Text(repostsOnly ? 'ما عندك إعادات نشر بعد' : 'ما نشرت فيديوهات بعد', style: const TextStyle(color: Colors.white54)));
      return ListView.separated(
        padding: const EdgeInsets.all(12), itemCount: rows.length,
        separatorBuilder: (_, __) => const Divider(color: Colors.white12),
        itemBuilder: (context, i) => ListTile(
          leading: const Icon(Icons.play_circle_outline, color: accent, size: 34),
          title: Text((rows[i]['caption'] ?? 'فيديو بدون وصف').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(repostsOnly ? 'أعدت نشره' : 'منشورك'),
        ),
      );
    },
  );
}

class CreatorAnalyticsPage extends StatefulWidget {
  const CreatorAnalyticsPage({super.key});
  @override
  State<CreatorAnalyticsPage> createState() => _CreatorAnalyticsPageState();
}

class _CreatorAnalyticsPageState extends State<CreatorAnalyticsPage> {
  late Future<List<Map<String, dynamic>>> _analytics;
  @override
  void initState() {
    super.initState();
    _analytics = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final posts = await client.from('posts')
        .select('id,caption,created_at')
        .eq('author_id', uid)
        .order('created_at', ascending: false)
        .limit(50);
    final result = <Map<String, dynamic>>[];
    for (final post in posts) {
      final raw = await client.rpc('get_creator_post_analytics', params: {
        'p_post_id': post['id'],
      });
      final rows = List<Map<String, dynamic>>.from(raw);
      final stats = rows.isEmpty ? <String, dynamic>{} : rows.first;
      result.add({
        ...Map<String, dynamic>.from(post),
        'view_count': stats['view_count'] ?? 0,
        'total_watch_ms': stats['total_watch_ms'] ?? 0,
        'average_watch_ms': stats['average_watch_ms'] ?? 0,
        'completion_count': stats['completion_count'] ?? 0,
      });
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('إحصائيات صانع المحتوى'),
      actions: [IconButton(onPressed: () => setState(() => _analytics = _load()), icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _analytics,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('تعذر تحميل الإحصائيات: ${snapshot.error}', textAlign: TextAlign.center),
          ));
        }
        final posts = snapshot.data ?? [];
        final views = posts.fold<int>(0, (sum, p) => sum + ((p['view_count'] as num?)?.toInt() ?? 0));
        final watched = posts.fold<int>(0, (sum, p) => sum + ((p['total_watch_ms'] as num?)?.toInt() ?? 0));
        final completed = posts.fold<int>(0, (sum, p) => sum + ((p['completion_count'] as num?)?.toInt() ?? 0));
        final averageWatchMs = views == 0 ? 0 : watched ~/ views;
        final completionRate = views == 0 ? 0.0 : completed * 100 / views;
        return ListView(padding: const EdgeInsets.all(16), children: [
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.7,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              _AnalyticsTile(label: 'المشاهدات المسجلة', value: views.toString(), icon: Icons.visibility_outlined),
              _AnalyticsTile(label: 'وقت المشاهدة', value: '${(watched / 60000).toStringAsFixed(1)} دقيقة', icon: Icons.timer_outlined),
              _AnalyticsTile(label: 'مشاهدات مكتملة', value: completed.toString(), icon: Icons.check_circle_outline),
              _AnalyticsTile(label: 'متوسط المشاهدة', value: '${(averageWatchMs / 1000).toStringAsFixed(1)} ث', icon: Icons.timelapse_rounded),
              _AnalyticsTile(label: 'نسبة الإكمال', value: '${completionRate.toStringAsFixed(1)}%', icon: Icons.donut_large_rounded),
              _AnalyticsTile(label: 'عدد الفيديوهات', value: posts.length.toString(), icon: Icons.video_library_outlined),
            ],
          ),
          const SizedBox(height: 20),
          const Text('أداء الفيديوهات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (posts.isEmpty) const Padding(
            padding: EdgeInsets.all(24),
            child: Text('انشر فيديوهاتك حتى تظهر إحصائياتها هنا.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
          ),
          ...posts.map((post) => Card(
            color: Theme.of(context).colorScheme.surface,
            child: ListTile(
              title: Text((post['caption'] ?? 'فيديو بدون وصف').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('المشاهدات: ${post['view_count']}  •  المكتملة: ${post['completion_count']}'),
              trailing: Text('${((post['total_watch_ms'] as num).toDouble() / 60000).toStringAsFixed(1)} د', style: const TextStyle(color: accent)),
            ),
          )),
        ]);
      },
    ),
  );
}

class _AnalyticsTile extends StatelessWidget {
  const _AnalyticsTile({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14)),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: accent),
      const SizedBox(height: 6),
      Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white60)),
    ]),
  );
}

class AdminGemTopupsPage extends StatefulWidget {
  const AdminGemTopupsPage({super.key});
  @override
  State<AdminGemTopupsPage> createState() => _AdminGemTopupsPageState();
}

class _AdminGemTopupsPageState extends State<AdminGemTopupsPage> {
  late Future<List<Map<String, dynamic>>> _requests;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _requests = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client.from('gem_topup_requests')
      .select('id,user_id,provider,amount_minor,currency,gems_requested,provider_reference,created_at')
      .eq('status','pending').order('created_at',ascending: true);
    return List<Map<String,dynamic>>.from(rows);
  }

  Future<void> _review(Map<String,dynamic> item, bool approve) async {
    final id=item['id'].toString();
    if(_busy.contains(id)) return;
    setState(()=>_busy.add(id));
    try {
      await Supabase.instance.client.rpc('review_gem_topup_request',params:{
        'p_request_id':id,'p_approve':approve,
      });
      if(!mounted)return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text(approve?'تم تأكيد الشحن وإضافة 💎 إلى المحفظة':'تم رفض طلب الشحن'),
      ));
      setState(()=>_requests=_load());
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تنفيذ المراجعة: $e')));
    } finally {
      if(mounted)setState(()=>_busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('مراجعة طلبات الشحن')),
    body:FutureBuilder<List<Map<String,dynamic>>>(
      future:_requests,
      builder:(context,snapshot){
        if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return Center(child:Text('تعذر تحميل الطلبات: ${snapshot.error}'));
        final rows=snapshot.data??[];
        if(rows.isEmpty)return const Center(child:Text('لا توجد طلبات شحن معلّقة'));
        return ListView.builder(
          padding:const EdgeInsets.all(12),itemCount:rows.length,
          itemBuilder:(context,index){
            final item=rows[index];final id=item['id'].toString();final busy=_busy.contains(id);
            final provider=switch(item['provider']){
              'mastercard'=>'Mastercard','qi_card'=>'Qi Card','google_play'=>'Google Play',
              'zain_iraq'=>'Zain Iraq','asiacell'=>'Asiacell','korek'=>'Korek',_=>'Other',
            };
            return Card(child:Padding(
              padding:const EdgeInsets.all(12),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text("${item['gems_requested']} 💎 • ${item['amount_minor']} ${item['currency']}",
                  style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
                const SizedBox(height:5),
                Text('الطريقة: $provider'),
                Text("معرّف المستخدم: ${item['user_id']}"),
                if(item['provider_reference']!=null)Text("مرجع الدفع: ${item['provider_reference']}"),
                const SizedBox(height:10),
                Row(children:[
                  Expanded(child:FilledButton(
                    onPressed:busy?null:()=>_review(item,true),
                    child:const Text('تأكيد الدفع وإضافة 💎'),
                  )),
                  const SizedBox(width:8),
                  Expanded(child:OutlinedButton(
                    onPressed:busy?null:()=>_review(item,false),
                    child:const Text('رفض'),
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

class AdminReviewPage extends StatefulWidget {
  const AdminReviewPage({super.key});
  @override
  State<AdminReviewPage> createState() => _AdminReviewPageState();
}

class _AdminReviewPageState extends State<AdminReviewPage> {
  late Future<List<Map<String, dynamic>>> _pending;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _pending = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client.from('posts')
      .select('id, author_id, caption, media_path, created_at')
      .eq('moderation_status', 'pending')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _review(Map<String, dynamic> post, String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('posts')
        .update({'moderation_status': status}).eq('id', post['id']);
      if (status == 'rejected' && post['media_path'] != null) {
        try {
          await Supabase.instance.client.storage.from('vedoro-videos')
            .remove([post['media_path'].toString()]);
        } catch (_) {}
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status == 'approved' ? 'تمت الموافقة ونشر الفيديو 💜' : 'تم رفض الفيديو')),
      );
      setState(() => _pending = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تنفيذ المراجعة: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مراجعة المنشورات')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _pending,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الطلبات: ${snapshot.error}'));
        final posts = snapshot.data ?? [];
        if (posts.isEmpty) return const Center(child: Text('ماكو فيديوهات بانتظار المراجعة حالياً'));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            return Card(
              color: Theme.of(context).colorScheme.surface,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text((post['caption'] ?? '').toString().isEmpty ? 'فيديو بدون وصف' : post['caption'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('صاحب المنشور: ${post['author_id']}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: FilledButton(
                      onPressed: _busy ? null : () => _review(post, 'approved'),
                      style: FilledButton.styleFrom(backgroundColor: Colors.green.shade700),
                      child: const Text('موافقة ونشر'),
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: OutlinedButton(
                      onPressed: _busy ? null : () => _review(post, 'rejected'),
                      child: const Text('رفض'),
                    )),
                  ]),
                ]),
              ),
            );
          },
        );
      },
    ),
  );
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    Text(label, style: const TextStyle(color: Colors.white54)),
  ]);
}

class SimplePage extends StatelessWidget {
  const SimplePage({super.key, required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('VEDORO', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 27, letterSpacing: 2)),
        const SizedBox(height: 28),
        Icon(icon, size: 68, color: accent),
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.6)),
      ]),
    ),
  );
}).hasMatch(value)) return 'استخدم أحرفاً إنجليزية وأرقاماً وشرطة سفلية فقط';
                return null;
              },
            ),
            TextFormField(
              controller: displayName,
              enabled: !displayNameLocked,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: 'الاسم الظاهر',
                helperText: cooldownText(displayNameAvailableAt, 7),
              ),
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.length < 2) return 'الاسم الظاهر قصير جداً';
                if (value.length > 40) return 'الاسم الظاهر طويل جداً';
                return null;
              },
            ),
            TextFormField(controller: bio, maxLength: 160, maxLines: 3, decoration: const InputDecoration(labelText: 'نبذة عنك')),
            const SizedBox(height: 12),
            FilledButton(onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            }, style: FilledButton.styleFrom(backgroundColor: accent, minimumSize: const Size.fromHeight(46)), child: const Text('حفظ التغييرات')),
          ])),
        ),
      )),
    );
    if (save == true) {
      setState(() => _editing = true);
      try {
        final normalizedUsername = username.text.trim().toLowerCase();
        await Supabase.instance.client.from('profiles').update({
          'username': normalizedUsername,
          'display_name': displayName.text.trim(),
          'bio': bio.text.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', Supabase.instance.client.auth.currentUser!.id);
        if (mounted) {
          setState(() => _profile = _loadProfile());
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث ملفك الشخصي 💜')));
        }
      } catch (e) {
        if (mounted) {
          final errorText = e.toString();
          final message = errorText.contains('username_change_cooldown')
              ? 'ما تگدر تغيّر اليوزر إلا بعد مرور 30 يوم على آخر تغيير.'
              : errorText.contains('display_name_change_cooldown')
                  ? 'ما تگدر تغيّر الاسم الظاهر إلا بعد مرور 7 أيام على آخر تغيير.'
                  : errorText.contains('profiles_username_normalized_unique_idx') ||
                          errorText.contains('23505')
                      ? 'اسم المستخدم محجوز بالفعل، اختَر اسماً آخر.'
                      : 'تعذر تحديث الملف: $e';
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        }
      } finally {
        if (mounted) setState(() => _editing = false);
      }
    }
    username.dispose(); displayName.dispose(); bio.dispose();
  }

  Future<Map<String, int>> _loadStats() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return {'videos': 0, 'followers': 0, 'following': 0, 'likes': 0};
    final results = await Future.wait([
      client.from('posts').select('id').eq('author_id', user.id).eq('moderation_status', 'approved'),
      client.from('follows').select('follower_id').eq('followed_id', user.id),
      client.from('follows').select('followed_id').eq('follower_id', user.id),
    ]);
    final posts = results[0] as List;
    var totalLikes = 0;
    if (posts.isNotEmpty) {
      final postIds = posts.map((post) => post['id'].toString()).toList();
      final likeRows = await client.from('post_likes')
          .select('post_id')
          .inFilter('post_id', postIds);
      totalLikes = likeRows.length;
    }
    return {
      'videos': posts.length,
      'followers': (results[1] as List).length,
      'following': (results[2] as List).length,
      'likes': totalLikes,
    };
  }

  Future<void> _refreshProfile() async {
    setState(() {
      _profile = _loadProfile();
      _stats = _loadStats();
      _highlights = _loadHighlights();
    });
    await Future.wait([_profile, _stats, _highlights]);
  }

  Widget _profileAction(IconData icon, String label, VoidCallback onTap) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: accent, size: 22),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return SafeArea(
      child: Column(
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _profile,
            builder: (context, profileSnapshot) {
              final p = profileSnapshot.data ?? {};
              final username = (p['username'] ?? 'user').toString();
              final displayName = (p['display_name'] ?? username).toString();
              final bio = (p['bio'] ?? '').toString();
              final avatarPath = p['avatar_path']?.toString();
              final avatarUrl = avatarPath == null || avatarPath.isEmpty
                  ? null
                  : Supabase.instance.client.storage.from('vedoro-avatars').getPublicUrl(avatarPath);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 5, 12, 2),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'الإعدادات',
                          onPressed: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => SettingsPage(
                              onEditProfile: () async {
                                final current = await _profile;
                                if (mounted) _editProfile(current);
                              },
                            ),
                          )),
                          icon: const Icon(Icons.menu_rounded, size: 27),
                        ),
                        IconButton(
                          tooltip: 'تحديث الصفحة',
                          onPressed: _editing ? null : _refreshProfile,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                        const Spacer(),
                        if (p['is_verified'] == true)
                          const Padding(
                            padding: EdgeInsets.only(left: 5),
                            child: Icon(Icons.verified_rounded, color: Color(0xFF36A3FF), size: 19),
                          ),
                        Text('@$username', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 5),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70),
                        const Spacer(),
                        IconButton(
                          tooltip: 'زيارات الملف الشخصي',
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileViewsPage())),
                          icon: const Icon(Icons.visibility_outlined, size: 24),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: FutureBuilder<Map<String, int>>(
                            future: _stats,
                            builder: (context, statsSnapshot) {
                              final stats = statsSnapshot.data ?? {'videos': 0, 'followers': 0, 'following': 0};
                              return Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _ProfileStat(value: '${stats['videos'] ?? 0}', label: 'منشورات'),
                                  InkWell(
                                    onTap: () => Navigator.push(context, MaterialPageRoute(
                                      builder: (_) => FollowListPage(userId: user!.id, showFollowers: true),
                                    )),
                                    child: _ProfileStat(value: '${stats['followers'] ?? 0}', label: 'المتابعون'),
                                  ),
                                  InkWell(
                                    onTap: () => Navigator.push(context, MaterialPageRoute(
                                      builder: (_) => FollowListPage(userId: user!.id, showFollowers: false),
                                    )),
                                    child: _ProfileStat(value: '${stats['following'] ?? 0}', label: 'يتابع'),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: accent, width: 2.5),
                              ),
                              child: CircleAvatar(
                                radius: 43,
                                backgroundColor: accent.withValues(alpha: .22),
                                backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
                                child: avatarUrl == null ? const Icon(Icons.person, size: 43, color: Colors.white) : null,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Material(
                                color: accent,
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: 'تغيير الصورة الشخصية',
                                  onPressed: _editing ? null : _changeAvatar,
                                  icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                                  constraints: const BoxConstraints.tightFor(width: 29, height: 29),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 2),
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: Supabase.instance.client.from('profile_views').select('id')
                        .eq('profile_id', user!.id).order('viewed_at', ascending: false).limit(100),
                      builder: (context, snap) => Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileViewsPage())),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.visibility_outlined, size: 13, color: accent),
                              const SizedBox(width: 4),
                              Text('زيارات الملف الشخصي • ${snap.data?.length ?? 0}',
                                style: const TextStyle(fontSize: 9, color: Colors.white54)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text('@$username', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        if (bio.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(bio, maxLines: 4, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, height: 1.45)),
                        ],
                        if (p['is_private'] == true)
                          const Padding(
                            padding: EdgeInsets.only(top: 5),
                            child: Row(children: [
                              Icon(Icons.lock_outline_rounded, size: 13, color: accent),
                              SizedBox(width: 5),
                              Text('حساب خاص', style: TextStyle(color: accent, fontSize: 11)),
                            ]),
                          ),

                        if (p['verification_status'] == 'pending')
                          const Text('طلب التوثيق قيد مراجعة الإدارة',
                            style: TextStyle(color: accent, fontSize: 11)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _editing ? null : () => _editProfile(p),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              backgroundColor: Colors.white.withValues(alpha: .07),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('تعديل الملف الشخصي'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              try {
                                await SharePlus.instance.share(ShareParams(text: '$displayName (@$username) على VEDORO'));
                              } catch (e) {
                                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذرت مشاركة الملف: $e')));
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              backgroundColor: Colors.white.withValues(alpha: .07),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('مشاركة الملف الشخصي'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FutureBuilder<bool>(
                    future: Supabase.instance.client.from('app_admins').select('user_id')
                      .eq('user_id', user?.id ?? '').maybeSingle().then((row) => row != null),
                    builder: (context, snapshot) => snapshot.data == true
                      ? Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminReviewPage())),
                            icon: const Icon(Icons.admin_panel_settings_outlined, size: 17),
                            label: const Text('مراجعة المنشورات'),
                          ),
                        )
                      : const SizedBox.shrink(),
                  ),
                ],
              );
            },
          ),
          const Divider(height: 1, color: Colors.white12),
          Expanded(
            child: DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  const TabBar(
                    indicatorColor: accent,
                    labelColor: accent,
                    unselectedLabelColor: Colors.white54,
                    tabs: [
                      Tab(icon: Icon(Icons.grid_on_rounded), text: 'المنشورات'),
                      Tab(icon: Icon(Icons.repeat_rounded), text: 'إعادة النشر'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(children: [
                      _ProfilePostList(repostsOnly: false),
                      _ProfilePostList(repostsOnly: true),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AccountCenterPage extends StatefulWidget {
  const AccountCenterPage({super.key, required this.onEditProfile});
  final VoidCallback onEditProfile;
  @override
  State<AccountCenterPage> createState() => _AccountCenterPageState();
}

class _AccountCenterPageState extends State<AccountCenterPage> {
  late Future<Map<String, dynamic>?> _profile;
  @override
  void initState() {
    super.initState();
    final user = Supabase.instance.client.auth.currentUser;
    _profile = user == null
        ? Future.value(null)
        : Supabase.instance.client.from('profiles')
            .select('username, display_name, avatar_path')
            .eq('id', user.id).maybeSingle();
  }

  void _info(String title, String body) {
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title), content: Text(body),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسناً'))],
    ));
  }

  Widget _centerTile({
    required IconData icon, required String title, required String subtitle,
    required VoidCallback onTap,
  }) => ListTile(
    minVerticalPadding: 13,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    leading: Icon(icon, color: accent, size: 27),
    title: Text(title, textAlign: TextAlign.right,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
    subtitle: Text(subtitle, textAlign: TextAlign.right,
      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .58))),
    trailing: const Icon(Icons.chevron_left_rounded, color: Colors.white54, size: 24),
    onTap: onTap,
  );

  Widget _group(List<Widget> children) => Container(
    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: .70),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: accent.withValues(alpha: .24)),
    ),
    child: Column(children: [
      for (var i = 0; i < children.length; i++) ...[
        children[i],
        if (i != children.length - 1)
          Divider(height: 1, indent: 15, endIndent: 15,
            color: Theme.of(context).dividerColor.withValues(alpha: .35)),
      ],
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مركز الحسابات', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'إغلاق',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          const SizedBox(height: 12),
          const Icon(Icons.hub_rounded, color: accent, size: 38),
          const SizedBox(height: 8),
          const Center(child: Text('مركز الحسابات',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 10),
            child: Text(
              'يمكنك إدارة معلومات حسابك وتجربتك وإعدادات الأمان والخصوصية في VEDORO من مكان واحد.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.6,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .72)),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: .45)),
              color: Theme.of(context).colorScheme.surface.withValues(alpha: .65),
            ),
            child: FutureBuilder<Map<String, dynamic>?>(
              future: _profile,
              builder: (context, snapshot) {
                final p = snapshot.data ?? {};
                final username = (p['username'] ?? user?.email?.split('@').first ?? 'مستخدم').toString();
                final displayName = (p['display_name'] ?? username).toString();
                final path = p['avatar_path']?.toString();
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  leading: VedoroAvatar(path: path, radius: 27),
                  title: const Text('الملفات الشخصية والتفاصيل الشخصية',
                    textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text('$displayName  •  @$username\nملف شخصي واحد',
                      textAlign: TextAlign.right, style: const TextStyle(height: 1.5)),
                  ),
                  trailing: const Icon(Icons.chevron_left_rounded, color: Colors.white54),
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => AccountCenterPage(onEditProfile: widget.onEditProfile))),
                );
              },
            ),
          ),
          _group([
            _centerTile(icon: Icons.insights_rounded, title: 'إحصائيات صانع المحتوى',
              subtitle: 'قسم مستقل لمشاهداتك وأداء منشوراتك',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatorAnalyticsPage()))),
          ]),
          _group([
            _centerTile(icon: Icons.shield_outlined, title: 'كلمة السر والأمان',
              subtitle: 'تغيير كلمة المرور ومراجعة جلسة الدخول',
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const AccountSecurityPage()))),
            _centerTile(icon: Icons.hub_outlined, title: 'التجارب المتصلة',
              subtitle: 'إدارة ميزات VEDORO والربط بين خدمات التطبيق',
              onTap: () => _info('التجارب المتصلة',
                'ستظهر هنا الخدمات والتجارب المرتبطة بحساب VEDORO عند توفرها.')),
            _centerTile(icon: Icons.admin_panel_settings_outlined, title: 'المعلومات والأذونات الخاصة بك',
              subtitle: 'مراجعة معلوماتك وأذونات التطبيق',
              onTap: () => _info('المعلومات والأذونات الخاصة بك',
                'يمكنك إدارة أذونات الكاميرا والميكروفون والصور والموقع من إعدادات جهازك.')),
            _centerTile(icon: Icons.campaign_outlined, title: 'تفضيلات الإعلانات',
              subtitle: 'إدارة تفضيلات المحتوى الترويجي داخل VEDORO',
              onTap: () => _info('تفضيلات الإعلانات',
                'لا تتوفر حالياً إعدادات إعلانات مخصصة في VEDORO.')),
            _centerTile(icon: Icons.photo_library_outlined, title: 'معرض الوسائط الخاص بك',
              subtitle: 'إدارة الفيديوهات والمنشورات التي شاركتها',
              onTap: () => _info('معرض الوسائط الخاص بك',
                'يمكنك مشاهدة منشوراتك وفيديوهاتك من تبويب الملف الشخصي.')),
          ]),
          _group([
            _centerTile(icon: Icons.manage_accounts_outlined, title: 'إدارة الحسابات',
              subtitle: 'معلومات الحساب والخصوصية وإعدادات الحساب',
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => SettingsPage(onEditProfile: widget.onEditProfile)))),
          ]),
          const SizedBox(height: 16),
          Center(child: Text('VEDORO',
            style: TextStyle(color: accent.withValues(alpha: .8),
              fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2))),
        ],
      ),
    );
  }
}

class AccountInformationPage extends StatefulWidget {
  const AccountInformationPage({super.key, required this.onEditProfile});
  final VoidCallback onEditProfile;
  @override
  State<AccountInformationPage> createState() => _AccountInformationPageState();
}

class _AccountInformationPageState extends State<AccountInformationPage> {
  final _country = TextEditingController();
  final _birth = TextEditingController();
  String? _gender;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    final meta = Supabase.instance.client.auth.currentUser?.userMetadata ?? {};
    _country.text = (meta['country'] ?? '').toString();
    _birth.text = (meta['birth_date'] ?? '').toString();
    _gender = meta['gender']?.toString();
  }
  @override
  void dispose() { _country.dispose(); _birth.dispose(); super.dispose(); }
  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(data: {
        'country': _country.text.trim(), 'birth_date': _birth.text.trim(), 'gender': _gender,
      }));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ معلومات الحساب')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
    } finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final email = user?.email ?? '—';
    return Scaffold(appBar: AppBar(title: const Text('معلومات الحساب')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Card(child: ListTile(leading: const Icon(Icons.mail_outline, color: accent), title: const Text('البريد الإلكتروني'), subtitle: Text(email), trailing: const Icon(Icons.verified_user_outlined))),
        Card(child: ListTile(leading: const Icon(Icons.person_outline, color: accent), title: const Text('الملف الشخصي'), subtitle: const Text('اسم المستخدم والاسم الظاهر والصورة والنبذة'), trailing: const Icon(Icons.chevron_left), onTap: widget.onEditProfile)),
        const SizedBox(height: 12),
        TextField(controller: _country, decoration: const InputDecoration(labelText: 'البلد', prefixIcon: Icon(Icons.public))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(value: _gender, decoration: const InputDecoration(labelText: 'الجنس', prefixIcon: Icon(Icons.person)),
          items: const [DropdownMenuItem(value: 'male', child: Text('ذكر')), DropdownMenuItem(value: 'female', child: Text('أنثى')), DropdownMenuItem(value: 'prefer_not_to_say', child: Text('أفضل عدم الإفصاح'))],
          onChanged: (v) => setState(() => _gender = v)),
        const SizedBox(height: 12),
        TextField(controller: _birth, readOnly: true, decoration: const InputDecoration(labelText: 'تاريخ الميلاد', prefixIcon: Icon(Icons.calendar_month)),
          onTap: () async { final d = await showDatePicker(context: context, initialDate: DateTime(2000,1,1), firstDate: DateTime(1900), lastDate: DateTime.now()); if (d != null) _birth.text = '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}'; setState(() {}); }),
        const SizedBox(height: 20),
        FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ معلومات الحساب')),
        const SizedBox(height: 12),
        const Text('ملاحظة: البلد والجنس وتاريخ الميلاد معلومات اختيارية، ويمكن تركها فارغة.', style: TextStyle(color: Colors.grey)),
      ]));
  }
}

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key});
  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}
class _AccountSecurityPageState extends State<AccountSecurityPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  @override
  void dispose() { _password.dispose(); _confirm.dispose(); super.dispose(); }
  Future<void> _changePassword() async {
    if (_password.text.length < 8) { _message('كلمة المرور يجب أن تكون 8 أحرف على الأقل'); return; }
    if (_password.text != _confirm.text) { _message('كلمتا المرور غير متطابقتين'); return; }
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: _password.text));
      _password.clear(); _confirm.clear();
      _message('تم تغيير كلمة المرور بنجاح');
    } catch (e) { _message('تعذر تغيير كلمة المرور: $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  void _message(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }
  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    final session = auth.currentSession;
    return Scaffold(appBar: AppBar(title: const Text('كلمة المرور وتسجيل الدخول')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        const Text('تغيير كلمة المرور', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة', prefixIcon: Icon(Icons.lock_outline))),
        const SizedBox(height: 12),
        TextField(controller: _confirm, obscureText: true, decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور', prefixIcon: Icon(Icons.lock_reset))),
        const SizedBox(height: 14),
        FilledButton(onPressed: _busy ? null : _changePassword, child: Text(_busy ? 'جارٍ التحديث...' : 'تحديث كلمة المرور')),
        const SizedBox(height: 28),
        const Text('الجلسات النشطة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Card(child: ListTile(leading: const Icon(Icons.phone_android, color: accent), title: const Text('هذا الجهاز - الجلسة الحالية'),
          subtitle: Text('البريد: ${user?.email ?? '—'}\nآخر تسجيل دخول: ${user?.lastSignInAt ?? 'غير متوفر'}\nانتهاء الجلسة: ${session?.expiresAt == null ? 'غير محدد' : DateTime.fromMillisecondsSinceEpoch(session!.expiresAt! * 1000).toLocal()}'),
          isThreeLine: true, trailing: const Icon(Icons.verified, color: Colors.green))),
        const Text('يعرض التطبيق الجلسة الحالية فقط. إدارة الجلسات على الأجهزة الأخرى تحتاج خدمة إدارية آمنة من الخادم، لذلك لم نعرض بيانات غير متاحة أو نوهمك بإمكانية إنهائها.', style: TextStyle(color: Colors.grey, height: 1.5)),
        const SizedBox(height: 20),
        OutlinedButton.icon(onPressed: () async {
          final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('تسجيل الخروج من هذا الجهاز؟'), actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تسجيل الخروج')),
          ]));
          if (yes == true) await auth.signOut();
        }, icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج من هذا الجهاز')),
      ]));
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.onEditProfile});
  final VoidCallback onEditProfile;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _loading = true;
  bool _saving = false;
  bool _isPrivate = false;
  bool _hideFollowers = false;
  bool _hideFollowing = false;
  bool _hideLikes = false;
  String _commentsPermission = 'everyone';
  String _messagesPermission = 'everyone';
  String _storyDefaultAudience = 'followers';
  String _mentionsPermission = 'everyone';
  bool _showActivityStatus = true;
  bool _showLastSeen = true;
  bool _showProfileViews = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPrivacy();
  }

  Future<void> _loadPrivacy() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return;
      final row = await Supabase.instance.client.from('profiles')
          .select('is_private, hide_followers, hide_following, hide_likes, comments_permission, messages_permission, story_default_audience, mentions_permission, show_activity_status, show_last_seen').eq('id', uid).maybeSingle();
      if (mounted) setState(() { _isPrivate = row?['is_private'] == true; _hideFollowers = row?['hide_followers'] == true; _hideFollowing = row?['hide_following'] == true; _hideLikes = row?['hide_likes'] == true; _commentsPermission = (row?['comments_permission'] ?? 'everyone').toString(); _messagesPermission = (row?['messages_permission'] ?? 'everyone').toString(); _storyDefaultAudience = (row?['story_default_audience'] ?? 'followers').toString(); _mentionsPermission = (row?['mentions_permission'] ?? 'everyone').toString(); _showActivityStatus = row?['show_activity_status'] != false; _showLastSeen = row?['show_last_seen'] != false; _showProfileViews = row?['show_profile_views'] != false; });
    } catch (_) {
      if (mounted) _showMessage('تعذر تحميل إعداد الخصوصية');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setPrivate(bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({
        'is_private': value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', uid);
      if (mounted) {
        setState(() => _isPrivate = value);
        _showMessage(value
          ? 'تم حفظ اختيار الحساب الخاص'
          : 'تم حفظ اختيار الحساب العام');
      }
    } catch (e) {
      if (mounted) _showMessage('تعذر حفظ الإعداد: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setFollowVisibility({bool? followers, bool? following}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      final values = <String, dynamic>{};
      if (followers != null) values['hide_followers'] = followers;
      if (following != null) values['hide_following'] = following;
      await Supabase.instance.client.from('profiles').update(values).eq('id', uid);
      if (!mounted) return;
      setState(() { if (followers != null) _hideFollowers = followers; if (following != null) _hideFollowing = following; });
      _showMessage('تم حفظ إعدادات إخفاء القوائم');
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setPrivacyOption(String column, String value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({column: value}).eq('id', uid);
      if (!mounted) return;
      setState(() {
        if (column == 'comments_permission') _commentsPermission = value;
        if (column == 'messages_permission') _messagesPermission = value;
        if (column == 'story_default_audience') _storyDefaultAudience = value;
        if (column == 'mentions_permission') _mentionsPermission = value;
      });
      _showMessage('تم حفظ إعداد الخصوصية');
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setPresencePrivacy(String column, bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({column: value}).eq('id', uid);
      if (mounted) {
        setState(() { if (column == 'show_activity_status') _showActivityStatus = value; if (column == 'show_last_seen') _showLastSeen = value; });
        _showMessage('تم حفظ إعداد الظهور');
      }
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setProfileViews(bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({'show_profile_views': value}).eq('id', uid);
      if (mounted) { setState(() => _showProfileViews = value); _showMessage(value ? 'تم تشغيل سجل زيارات الملف الشخصي' : 'تم إيقاف سجل زيارات الملف الشخصي'); }
    } catch (e) { if (mounted) _showMessage('تعذر حفظ إعداد الزيارات: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _setHideLikes(bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw Exception('انتهت جلسة الحساب');
      await Supabase.instance.client.from('profiles').update({'hide_likes': value}).eq('id', uid);
      if (mounted) { setState(() => _hideLikes = value); _showMessage('تم حفظ إعداد الإعجابات'); }
    } catch (e) { if (mounted) _showMessage('تعذر حفظ الإعداد: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  void _choosePrivacyOption(String title, String column, String current, List<MapEntry<String,String>> options) {
    showModalBottomSheet<void>(
      context: context, showDragHandle: true,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17))),
        ...options.map((option) => RadioListTile<String>(
          value: option.key, groupValue: current, title: Text(option.value),
          onChanged: (value) { if (value != null) { Navigator.pop(ctx); _setPrivacyOption(column, value); } },
        )),
        const SizedBox(height: 8),
      ])),
    );
  }

  Future<void> _chooseTheme(ThemeMode mode) async {
    appThemeMode.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vedoro_theme', mode == ThemeMode.light ? 'light' : 'dark');
  }

  Future<void> _chooseLanguage(Locale locale) async {
    appLocale.value = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vedoro_language', locale.languageCode);
  }

  void _showThemePicker() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(appTextForLanguage(appLocale.value.languageCode, 'theme'), style: const TextStyle(fontWeight: FontWeight.bold))),
          RadioListTile<ThemeMode>(
            value: ThemeMode.dark,
            groupValue: appThemeMode.value,
            title: Text(appText(context, 'dark')),
            secondary: const Icon(Icons.dark_mode_outlined),
            onChanged: (value) { if (value != null) { _chooseTheme(value); Navigator.pop(sheetContext); } },
          ),
          RadioListTile<ThemeMode>(
            value: ThemeMode.light,
            groupValue: appThemeMode.value,
            title: Text(appText(context, 'light')),
            secondary: const Icon(Icons.light_mode_outlined),
            onChanged: (value) { if (value != null) { _chooseTheme(value); Navigator.pop(sheetContext); } },
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }

  void _showLanguagePicker() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(appText(context, 'language'), style: const TextStyle(fontWeight: FontWeight.bold))),
            ...supportedAppLanguages.entries.map((entry) => RadioListTile<Locale>(
              value: entry.key,
              groupValue: appLocale.value,
              title: Text(entry.value),
              onChanged: (value) { if (value != null) { _chooseLanguage(value); Navigator.pop(sheetContext); } },
            )),
          ],
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openInfo(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surface,
        title: Text(title),
        content: Text(message, style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface.withValues(alpha: .75), height: 1.5)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسناً'))],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
    child: Align(alignment: Alignment.centerRight, child: Text(
      title, style: const TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.bold),
    )),
  );

  Widget _settingTile({
    required IconData icon, required String title, required String subtitle,
    required VoidCallback onTap, Color? iconColor, Widget? trailing,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
    leading: Container(
      width: 42, height: 42,
      decoration: BoxDecoration(color: (iconColor ?? accent).withValues(alpha: .13), borderRadius: BorderRadius.circular(14)),
      child: Icon(icon, color: iconColor ?? accent),
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
    subtitle: Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .58), fontSize: 11)),
    trailing: trailing ?? const Icon(Icons.chevron_left_rounded, color: Colors.white38),
  );

  bool _matches(String value) => _searchQuery.trim().isEmpty ||
      value.toLowerCase().contains(_searchQuery.trim().toLowerCase());

  Widget _settingsGroup(String title, List<Widget> children) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 15, 14, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(5, 0, 5, 8),
          child: Text(title, style: const TextStyle(
            color: accent, fontSize: 13, fontWeight: FontWeight.bold)),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface.withValues(alpha: .72),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: .35)),
          ),
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i != children.length - 1)
                Divider(height: 1, indent: 54, endIndent: 14,
                  color: Theme.of(context).dividerColor.withValues(alpha: .35)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _privacySwitch({
    required IconData icon, required String title, required String subtitle,
    required bool value, required ValueChanged<bool>? onChanged,
  }) => SwitchListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
    secondary: Icon(icon, color: accent, size: 23),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
    subtitle: Text(subtitle, style: TextStyle(
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .58), fontSize: 11)),
    value: value, onChanged: onChanged, activeColor: accent,
  );

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final account = <Widget>[
      if (_matches('مركز الحساب معلومات الحساب البريد الإلكتروني الملف الشخصي'))
        _settingTile(
          icon: Icons.person_outline_rounded, title: 'مركز الحساب',
          subtitle: user?.email ?? 'معلوماتك الشخصية وإدارة حسابك',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => AccountInformationPage(onEditProfile: widget.onEditProfile))),
        ),
      if (_matches('كلمة المرور الأمان تسجيل الدخول'))
        _settingTile(
          icon: Icons.lock_outline_rounded, title: 'كلمة المرور والأمان',
          subtitle: 'تغيير كلمة المرور ومراجعة الجلسة الحالية',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => const AccountSecurityPage())),
        ),
      if (_matches('الحسابات المحظورة الحظر'))
        _settingTile(
          icon: Icons.block_rounded, title: 'الحسابات المحظورة',
          subtitle: 'عرض الحسابات التي حظرتها وإلغاء الحظر',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => const BlockedAccountsPage())),
        ),
    ];
    final experience = <Widget>[
      if (_matches('المظهر الوضع الداكن النهاري'))
        _settingTile(
          icon: Icons.palette_outlined, title: 'المظهر',
          subtitle: appText(context, appThemeMode.value == ThemeMode.dark ? 'dark_enabled' : 'light_enabled'),
          trailing: Icon(appThemeMode.value == ThemeMode.dark ? Icons.dark_mode : Icons.light_mode, color: accent),
          onTap: _showThemePicker),
      if (_matches('اللغة اللغات'))
        _settingTile(
          icon: Icons.language_rounded, title: 'اللغة',
          subtitle: supportedAppLanguages[appLocale.value] ?? appText(context, 'language_ar'),
          onTap: _showLanguagePicker),
    ];
    final privacy = <Widget>[
      if (_matches('الحساب الخاص الخصوصية'))
        _privacySwitch(icon: Icons.lock_person_outlined, title: 'الحساب الخاص',
          subtitle: _loading ? 'جارٍ تحميل الإعداد...' : (_isPrivate ? 'حسابك خاص' : 'حسابك عام'),
          value: _isPrivate, onChanged: _loading || _saving ? null : _setPrivate),
      if (_matches('إخفاء المتابعين'))
        _privacySwitch(icon: Icons.visibility_off_outlined, title: 'إخفاء قائمة المتابعين',
          subtitle: 'منع الآخرين من رؤية الأشخاص الذين يتابعونك',
          value: _hideFollowers, onChanged: _loading || _saving ? null : (v) => _setFollowVisibility(followers: v)),
      if (_matches('إخفاء الذين أتابعهم'))
        _privacySwitch(icon: Icons.person_off_outlined, title: 'إخفاء قائمة الذين أتابعهم',
          subtitle: 'منع الآخرين من رؤية الحسابات التي تتابعها',
          value: _hideFollowing, onChanged: _loading || _saving ? null : (v) => _setFollowVisibility(following: v)),
      if (_matches('إخفاء الإعجابات'))
        _privacySwitch(icon: Icons.favorite_border_rounded, title: 'إخفاء إعجاباتك',
          subtitle: 'إخفاء نشاط الإعجاب عن المستخدمين الآخرين',
          value: _hideLikes, onChanged: _loading || _saving ? null : _setHideLikes),
      if (_matches('التعليقات'))
        _settingTile(icon: Icons.mode_comment_outlined, title: 'من يستطيع التعليق؟',
          subtitle: {'everyone':'الجميع','followers':'المتابعون فقط','none':'لا أحد'}[_commentsPermission]!,
          onTap: () => _choosePrivacyOption('صلاحية التعليقات', 'comments_permission', _commentsPermission, const [
            MapEntry('everyone','الجميع'), MapEntry('followers','المتابعون فقط'), MapEntry('none','لا أحد')])),
      if (_matches('الرسائل مراسلتك'))
        _settingTile(icon: Icons.mail_outline_rounded, title: 'من يستطيع مراسلتك؟',
          subtitle: {'everyone':'الجميع','following':'الحسابات التي تتابعها فقط','none':'لا أحد'}[_messagesPermission]!,
          onTap: () => _choosePrivacyOption('صلاحية الرسائل', 'messages_permission', _messagesPermission, const [
            MapEntry('everyone','الجميع'), MapEntry('following','الحسابات التي تتابعها فقط'), MapEntry('none','لا أحد')])),
      if (_matches('القصص الجمهور الافتراضي'))
        _settingTile(icon: Icons.auto_awesome_motion_outlined, title: 'الجمهور الافتراضي للقصص',
          subtitle: _storyDefaultAudience == 'close_friends' ? 'الأصدقاء المقرّبون' : 'المتابعون',
          onTap: () => _choosePrivacyOption('الجمهور الافتراضي للقصص', 'story_default_audience', _storyDefaultAudience, const [
            MapEntry('followers','المتابعون'), MapEntry('close_friends','الأصدقاء المقرّبون')])),
      if (_matches('إخفاء قصصي'))
        _settingTile(icon: Icons.visibility_off_outlined, title: 'إخفاء قصصي عن أشخاص',
          subtitle: 'تحديد الأشخاص الذين لا يشاهدون قصصك',
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoryHiddenUsersPage()))),
      if (_matches('الإشارات'))
        _settingTile(icon: Icons.alternate_email_rounded, title: 'من يستطيع الإشارة إليك؟',
          subtitle: {'everyone':'الجميع','followers':'المتابعون فقط','none':'لا أحد'}[_mentionsPermission]!,
          onTap: () => _choosePrivacyOption('صلاحية الإشارات', 'mentions_permission', _mentionsPermission, const [
            MapEntry('everyone','الجميع'), MapEntry('followers','المتابعون فقط'), MapEntry('none','لا أحد')])),
      if (_matches('حالة النشاط نشط'))
        _privacySwitch(icon: Icons.circle, title: 'إظهار حالة النشاط',
          subtitle: 'السماح للآخرين بمعرفة أنك نشط',
          value: _showActivityStatus, onChanged: _loading || _saving ? null : (v) => _setPresencePrivacy('show_activity_status', v)),
      if (_matches('آخر ظهور'))
        _privacySwitch(icon: Icons.access_time_rounded, title: 'إظهار آخر ظهور',
          subtitle: 'السماح بعرض آخر وقت نشاط لك',
          value: _showLastSeen, onChanged: _loading || _saving ? null : (v) => _setPresencePrivacy('show_last_seen', v)),
      if (_matches('زيارات الملف الشخصي سجل الزيارات'))
        _privacySwitch(icon: Icons.visibility_outlined, title: 'سجل زيارات الملف الشخصي',
          subtitle: 'السماح بتسجيل زياراتك وإظهار من زار ملفك، ويمكنك إيقافه بأي وقت',
          value: _showProfileViews, onChanged: _loading || _saving ? null : _setProfileViews),
    ];
    final about = <Widget>[
      if (_matches('حول التطبيق عن vedoro'))
        _settingTile(icon: Icons.info_outline_rounded, title: 'حول VEDORO',
          subtitle: 'منصتك الاجتماعية للفيديوهات والقصص والرسائل',
          onTap: () => _openInfo('VEDORO', 'مجتمع يجمع الفيديوهات القصيرة والقصص والرسائل في تجربة واحدة.')),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0, centerTitle: false,
        title: const Text('الإعدادات',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: TextField(
              textAlign: TextAlign.right,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'بحث في الإعدادات',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .55),
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 2),
            child: Row(children: [
              const Icon(Icons.play_circle_fill_rounded, color: accent, size: 27),
              const SizedBox(width: 8),
              const Text('VEDORO', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1)),
              const Spacer(),
              Text('حسابك وتجربتك', style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .55), fontSize: 12)),
            ]),
          ),
          _settingsGroup('حسابك', account),
          _settingsGroup('طريقة استخدام VEDORO', experience),
          _settingsGroup('الخصوصية', privacy),
          _settingsGroup('معلومات التطبيق', about),
          if (_matches('تسجيل الخروج خروج logout'))
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 20, 14, 8),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: BorderSide(color: Colors.redAccent.withValues(alpha: .65)),
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                icon: const Icon(Icons.logout_rounded), label: const Text('تسجيل الخروج'),
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      title: const Text('تسجيل الخروج؟'),
                      content: const Text('هل تريد تسجيل الخروج من حساب VEDORO؟'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                        TextButton(onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('خروج', style: TextStyle(color: Colors.redAccent))),
                      ]));
                  if (confirm == true) await Supabase.instance.client.auth.signOut();
                }),
            ),
          if (_searchQuery.isNotEmpty && account.isEmpty && experience.isEmpty && privacy.isEmpty && about.isEmpty)
            const Padding(padding: EdgeInsets.all(32),
              child: Center(child: Text('ما لقينا إعداد بهذا الاسم'))),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class StoryHiddenUsersPage extends StatefulWidget {
  const StoryHiddenUsersPage({super.key});
  @override
  State<StoryHiddenUsersPage> createState() => _StoryHiddenUsersPageState();
}
class _StoryHiddenUsersPageState extends State<StoryHiddenUsersPage> {
  bool _loading = true;
  final Set<String> _hidden = {};
  List<Map<String,dynamic>> _people = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final client=Supabase.instance.client; final uid=client.auth.currentUser!.id;
      final following=await client.from('follows').select('followed_id').eq('follower_id',uid);
      final ids=following.map((x)=>x['followed_id'].toString()).toList();
      if(ids.isNotEmpty) {
        final profiles=await client.from('profiles').select('id,username,display_name,avatar_path').inFilter('id',ids).order('username');
        _people=profiles.map((x)=>Map<String,dynamic>.from(x)).toList();
      }
      final rows=await client.from('story_hidden_users').select('hidden_user_id').eq('owner_id',uid);
      _hidden.addAll(rows.map((x)=>x['hidden_user_id'].toString()));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تحميل القائمة: $e'))); }
    finally { if(mounted) setState(()=>_loading=false); }
  }
  Future<void> _toggle(String id,bool value) async {
    final client=Supabase.instance.client; final uid=client.auth.currentUser!.id;
    try {
      if(value) await client.from('story_hidden_users').upsert({'owner_id':uid,'hidden_user_id':id});
      else await client.from('story_hidden_users').delete().eq('owner_id',uid).eq('hidden_user_id',id);
      if(mounted) setState(()=>value?_hidden.add(id):_hidden.remove(id));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تحديث القائمة: $e'))); }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('إخفاء قصصي عن أشخاص')),
    body:_loading?const Center(child:CircularProgressIndicator(color:accent)):
      _people.isEmpty?const Center(child:Text('تابع حسابات أولاً حتى تتمكن من تحديد من تخفي عنه قصصك')):
      ListView(children:[
        const Padding(padding:EdgeInsets.all(16),child:Text('الأشخاص المحددون هنا لن يتمكنوا من مشاهدة قصصك الجديدة أو المميزة.',style:TextStyle(color:Colors.grey))),
        ..._people.map((p){
          final id=p['id'].toString(); final name=(p['display_name']??p['username']??'مستخدم').toString();
          return SwitchListTile(
            secondary:const CircleAvatar(child:Icon(Icons.person_outline)),
            title:Text(name),subtitle:Text('@${p['username']??''}'),
            value:_hidden.contains(id),onChanged:(v)=>_toggle(id,v),
          );
        }),
      ]),
  );
}

class FollowListPage extends StatefulWidget {
  const FollowListPage({super.key, required this.userId, required this.showFollowers});
  final String userId;
  final bool showFollowers;
  @override
  State<FollowListPage> createState() => _FollowListPageState();
}
class _FollowListPageState extends State<FollowListPage> {
  late Future<List<Map<String, dynamic>>> _future;
  bool _hidden = false;
  @override
  void initState() { super.initState(); _future = _load(); }
  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final me = client.auth.currentUser?.id;
    final target = await client.from('profiles').select('hide_followers, hide_following')
      .eq('id', widget.userId).maybeSingle();
    final hiddenField = widget.showFollowers ? 'hide_followers' : 'hide_following';
    _hidden = me != widget.userId && target != null && target[hiddenField] == true;
    if (_hidden) return [];
    final rows = widget.showFollowers
      ? await client.from('follows').select('follower_id').eq('followed_id', widget.userId)
      : await client.from('follows').select('followed_id').eq('follower_id', widget.userId);
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => (widget.showFollowers ? r['follower_id'] : r['followed_id']).toString()).toList();
    final profiles = await client.from('profiles').select('id, username, display_name, avatar_path').inFilter('id', ids);
    return profiles.map((p) => Map<String,dynamic>.from(p)).toList();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.showFollowers ? 'المتابعون' : 'يتابع')),
    body: FutureBuilder<List<Map<String,dynamic>>>(future: _future, builder: (context,snapshot) {
      if(snapshot.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator(color:accent));
      if(snapshot.hasError) return Center(child:Text('تعذر تحميل القائمة: ${snapshot.error}'));
      if(_hidden) return const Center(child:Text('صاحب الحساب أخفى هذه القائمة'));
      final rows=snapshot.data ?? [];
      if(rows.isEmpty) return const Center(child:Text('لا توجد حسابات لعرضها حالياً'));
      return ListView.builder(itemCount:rows.length,itemBuilder:(context,i) {
        final p=rows[i]; final name=(p['display_name'] ?? p['username'] ?? 'مستخدم').toString();
        return ListTile(leading: const CircleAvatar(child:Icon(Icons.person_outline)), title:Text(name), subtitle:Text('@${p['username'] ?? ''}'));
      });
    }),
  );
}

class FollowRequestsPage extends StatefulWidget {
  const FollowRequestsPage({super.key});
  @override
  State<FollowRequestsPage> createState() => _FollowRequestsPageState();
}

class _FollowRequestsPageState extends State<FollowRequestsPage> {
  late Future<List<Map<String, dynamic>>> _requests;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _requests = _loadRequests();
  }

  Future<List<Map<String, dynamic>>> _loadRequests() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final rows = await client.from('follow_requests')
        .select('id, requester_id, created_at')
        .eq('target_id', uid).eq('status', 'pending')
        .order('created_at', ascending: false);
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => r['requester_id'].toString()).toList();
    final profiles = await client.from('profiles')
        .select('id, username, display_name, avatar_path')
        .inFilter('id', ids);
    final byId = {for (final p in profiles) p['id'].toString(): p};
    return rows.map((r) => <String, dynamic>{
      'id': r['id'].toString(),
      'requester_id': r['requester_id'].toString(),
      'profile': byId[r['requester_id'].toString()],
    }).toList();
  }

  Future<void> _respond(Map<String, dynamic> request, bool accept) async {
    final id = request['id'].toString();
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await Supabase.instance.client.rpc('respond_to_follow_request', params: {
        'p_request_id': id, 'p_accept': accept,
      });
      if (!mounted) return;
      setState(() => _requests = _loadRequests());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accept ? 'تم قبول طلب المتابعة' : 'تم رفض طلب المتابعة'),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذرت معالجة الطلب: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('طلبات المتابعة'),
      actions: [IconButton(
        tooltip: 'تحديث',
        onPressed: () => setState(() => _requests = _loadRequests()),
        icon: const Icon(Icons.refresh),
      )],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _requests,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) return Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('تعذر تحميل الطلبات: ${snapshot.error}', textAlign: TextAlign.center),
        ));
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_add_alt_1_outlined, size: 56, color: accent),
            SizedBox(height: 12),
            Text('ما عندك طلبات متابعة حالياً'),
            SizedBox(height: 6),
            Text('طلبات الحسابات الخاصة راح تظهر هنا', style: TextStyle(color: Colors.white54)),
          ],
        ));
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white12),
          itemBuilder: (context, index) {
            final item = rows[index];
            final profile = item['profile'] as Map<String, dynamic>?;
            final username = (profile?['username'] ?? 'user').toString();
            final displayName = (profile?['display_name'] ?? username).toString();
            final busy = _busy.contains(item['id'].toString());
            return ListTile(
              leading: VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 23),
              title: Text(displayName),
              subtitle: Text('@$username', style: const TextStyle(color: Colors.white54)),
              trailing: busy ? const SizedBox(
                width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: accent),
              ) : Wrap(spacing: 2, children: [
                IconButton(
                  tooltip: 'قبول',
                  onPressed: () => _respond(item, true),
                  icon: const Icon(Icons.check_circle, color: Colors.greenAccent),
                ),
                IconButton(
                  tooltip: 'رفض',
                  onPressed: () => _respond(item, false),
                  icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent),
                ),
              ]),
            );
          },
        );
      },
    ),
  );
}

class BlockedAccountsPage extends StatefulWidget {
  const BlockedAccountsPage({super.key});
  @override
  State<BlockedAccountsPage> createState() => _BlockedAccountsPageState();
}

class _BlockedAccountsPageState extends State<BlockedAccountsPage> {
  late Future<List<Map<String, dynamic>>> _blocked;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _blocked = _loadBlocked();
  }

  Future<List<Map<String, dynamic>>> _loadBlocked() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final rows = await client.from('user_blocks')
        .select('blocked_id, created_at')
        .eq('blocker_id', uid)
        .order('created_at', ascending: false);
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => r['blocked_id'].toString()).toList();
    final profiles = await client.from('profiles')
        .select('id, username, display_name, avatar_path')
        .inFilter('id', ids);
    final byId = {for (final p in profiles) p['id'].toString(): p};
    return rows.map((r) {
      final profile = byId[r['blocked_id'].toString()];
      return <String, dynamic>{
        'id': r['blocked_id'].toString(),
        'created_at': r['created_at'],
        'profile': profile,
      };
    }).toList();
  }

  Future<void> _unblock(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    if (_busy.contains(id)) return;
    final profile = item['profile'] as Map<String, dynamic>?;
    final name = (profile?['username'] ?? 'هذا الحساب').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الحظر؟'),
        content: Text('تريد ترفع الحظر عن @$name؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إلغاء الحظر')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy.add(id));
    try {
      await Supabase.instance.client.from('user_blocks')
          .delete()
          .eq('blocker_id', Supabase.instance.client.auth.currentUser!.id)
          .eq('blocked_id', id);
      if (!mounted) return;
      setState(() => _blocked = _loadBlocked());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء الحظر')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إلغاء الحظر: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('الحسابات المحظورة'),
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: () => setState(() => _blocked = _loadBlocked()),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _blocked,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('تعذر تحميل الحسابات المحظورة: ${snapshot.error}', textAlign: TextAlign.center),
          ));
        }
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) {
          return const Center(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_user_outlined, size: 56, color: accent),
              SizedBox(height: 12),
              Text('ما عندك حسابات محظورة'),
              SizedBox(height: 6),
              Text('الحسابات التي تحظرها راح تظهر هنا', style: TextStyle(color: Colors.white54)),
            ],
          ));
        }
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white12),
          itemBuilder: (context, index) {
            final item = rows[index];
            final profile = item['profile'] as Map<String, dynamic>?;
            final username = (profile?['username'] ?? 'user').toString();
            final displayName = (profile?['display_name'] ?? username).toString();
            return ListTile(
              leading: VedoroAvatar(path: profile?['avatar_path']?.toString(), radius: 22),
              title: Text('@$username'),
              subtitle: Text(displayName),
              trailing: TextButton(
                onPressed: _busy.contains(item['id']) ? null : () => _unblock(item),
                child: _busy.contains(item['id'])
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('إلغاء الحظر'),
              ),
            );
          },
        );
      },
    ),
  );
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final Stream<List<Map<String, dynamic>>> _notifications;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    _notifications = client.from('notifications')
        .stream(primaryKey: ['id'])
        .eq('recipient_id', uid)
        .order('created_at', ascending: false);
  }

  IconData _icon(String type) => switch (type) {
    'follow' => Icons.person_add_alt_1,
    'follow_request' => Icons.person_add_alt_rounded,
    'follow_accepted' => Icons.verified_user_rounded,
    'follow_rejected' => Icons.person_remove_alt_1_rounded,
    'like' => Icons.favorite,
    'comment' => Icons.mode_comment_outlined,
    _ => Icons.notifications,
  };

  Color _iconColor(String type) => switch (type) {
    'follow_request' => accent,
    'follow_accepted' => Colors.greenAccent,
    'follow_rejected' => Colors.redAccent,
    'like' => Colors.pinkAccent,
    _ => accent,
  };

  Future<void> _markRead(String id) async {
    await Supabase.instance.client.from('notifications')
        .update({'is_read': true}).eq('id', id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('الإشعارات'),
      actions: [
        TextButton.icon(
          onPressed: () async {
            final uid = Supabase.instance.client.auth.currentUser?.id;
            if (uid == null) return;
            await Supabase.instance.client.from('notifications')
              .update({'is_read': true}).eq('recipient_id', uid).eq('is_read', false);
          },
          icon: const Icon(Icons.done_all, size: 18),
          label: const Text('قراءة الكل'),
        ),
      ],
    ),
    body: StreamBuilder<List<Map<String, dynamic>>>(
      stream: _notifications,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الإشعارات: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: accent));
        final rows = snapshot.data!;
        if (rows.isEmpty) return Center(child: Text(appTranslateText(appLocale.value.languageCode, 'ما عندك إشعارات حالياً 💜')));
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white12),
          itemBuilder: (context, index) {
            final row = rows[index];
            final type = (row['type'] ?? '').toString();
            final read = row['is_read'] == true;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: accent.withValues(alpha: .18),
                child: Icon(_icon(type), color: _iconColor(type)),
              ),
              title: Text(row['message']?.toString() ?? 'لديك إشعار جديد'),
              subtitle: Text(row['created_at']?.toString().replaceFirst('T', ' ').split('.').first ?? ''),
              trailing: type == 'follow'
                ? TextButton(onPressed: () async {
                    final actor = row['actor_id']?.toString();
                    final me = Supabase.instance.client.auth.currentUser?.id;
                    if (actor == null || me == null || actor == me) return;
                    try {
                      final existing = await Supabase.instance.client.from('follows').select('follower_id')
                        .eq('follower_id', me).eq('followed_id', actor).maybeSingle();
                      if (existing == null) await Supabase.instance.client.from('follows').insert({'follower_id': me, 'followed_id': actor});
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت متابعة هذا المستخدم')));
                    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذرت المتابعة: $e'))); }
                  }, child: const Text('متابعة بالمثل'))
                : (read ? null : Container(width: 9, height: 9, decoration: const BoxDecoration(color: accent, shape: BoxShape.circle))),
              tileColor: read ? null : accent.withValues(alpha: .06),
              onTap: () async {
                await _markRead(row['id'].toString());
                if (!mounted) return;
                if (type == 'follow_request') {
                  await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const FollowRequestsPage(),
                  ));
                  return;
                }
                if (row['post_id'] != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تمت قراءة الإشعار')),
                  );
                }
              },
            );
          },
        );
      },
    ),
  );
}

class _ProfilePostList extends StatelessWidget {
  const _ProfilePostList({required this.repostsOnly});
  final bool repostsOnly;

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    if (repostsOnly) {
      final reposts = await client.from('post_reposts').select('created_at, posts(id, caption, media_path, author_id)')
        .eq('user_id', uid).order('created_at', ascending: false);
      return reposts.where((x) => x['posts'] != null).map((x) => Map<String, dynamic>.from(x['posts'] as Map)).toList();
    }
    final rows = await client.from('posts').select('id, caption, media_path, author_id')
      .eq('author_id', uid).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _load(),
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: accent));
      if (snap.hasError) return Center(child: Text('تعذر تحميل القائمة: ${snap.error}'));
      final rows = snap.data ?? [];
      if (rows.isEmpty) return Center(child: Text(repostsOnly ? 'ما عندك إعادات نشر بعد' : 'ما نشرت فيديوهات بعد', style: const TextStyle(color: Colors.white54)));
      return ListView.separated(
        padding: const EdgeInsets.all(12), itemCount: rows.length,
        separatorBuilder: (_, __) => const Divider(color: Colors.white12),
        itemBuilder: (context, i) => ListTile(
          leading: const Icon(Icons.play_circle_outline, color: accent, size: 34),
          title: Text((rows[i]['caption'] ?? 'فيديو بدون وصف').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(repostsOnly ? 'أعدت نشره' : 'منشورك'),
        ),
      );
    },
  );
}

class CreatorAnalyticsPage extends StatefulWidget {
  const CreatorAnalyticsPage({super.key});
  @override
  State<CreatorAnalyticsPage> createState() => _CreatorAnalyticsPageState();
}

class _CreatorAnalyticsPageState extends State<CreatorAnalyticsPage> {
  late Future<List<Map<String, dynamic>>> _analytics;
  @override
  void initState() {
    super.initState();
    _analytics = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final posts = await client.from('posts')
        .select('id,caption,created_at')
        .eq('author_id', uid)
        .order('created_at', ascending: false)
        .limit(50);
    final result = <Map<String, dynamic>>[];
    for (final post in posts) {
      final raw = await client.rpc('get_creator_post_analytics', params: {
        'p_post_id': post['id'],
      });
      final rows = List<Map<String, dynamic>>.from(raw);
      final stats = rows.isEmpty ? <String, dynamic>{} : rows.first;
      result.add({
        ...Map<String, dynamic>.from(post),
        'view_count': stats['view_count'] ?? 0,
        'total_watch_ms': stats['total_watch_ms'] ?? 0,
        'average_watch_ms': stats['average_watch_ms'] ?? 0,
        'completion_count': stats['completion_count'] ?? 0,
      });
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('إحصائيات صانع المحتوى'),
      actions: [IconButton(onPressed: () => setState(() => _analytics = _load()), icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _analytics,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('تعذر تحميل الإحصائيات: ${snapshot.error}', textAlign: TextAlign.center),
          ));
        }
        final posts = snapshot.data ?? [];
        final views = posts.fold<int>(0, (sum, p) => sum + ((p['view_count'] as num?)?.toInt() ?? 0));
        final watched = posts.fold<int>(0, (sum, p) => sum + ((p['total_watch_ms'] as num?)?.toInt() ?? 0));
        final completed = posts.fold<int>(0, (sum, p) => sum + ((p['completion_count'] as num?)?.toInt() ?? 0));
        final averageWatchMs = views == 0 ? 0 : watched ~/ views;
        final completionRate = views == 0 ? 0.0 : completed * 100 / views;
        return ListView(padding: const EdgeInsets.all(16), children: [
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.7,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              _AnalyticsTile(label: 'المشاهدات المسجلة', value: views.toString(), icon: Icons.visibility_outlined),
              _AnalyticsTile(label: 'وقت المشاهدة', value: '${(watched / 60000).toStringAsFixed(1)} دقيقة', icon: Icons.timer_outlined),
              _AnalyticsTile(label: 'مشاهدات مكتملة', value: completed.toString(), icon: Icons.check_circle_outline),
              _AnalyticsTile(label: 'متوسط المشاهدة', value: '${(averageWatchMs / 1000).toStringAsFixed(1)} ث', icon: Icons.timelapse_rounded),
              _AnalyticsTile(label: 'نسبة الإكمال', value: '${completionRate.toStringAsFixed(1)}%', icon: Icons.donut_large_rounded),
              _AnalyticsTile(label: 'عدد الفيديوهات', value: posts.length.toString(), icon: Icons.video_library_outlined),
            ],
          ),
          const SizedBox(height: 20),
          const Text('أداء الفيديوهات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (posts.isEmpty) const Padding(
            padding: EdgeInsets.all(24),
            child: Text('انشر فيديوهاتك حتى تظهر إحصائياتها هنا.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
          ),
          ...posts.map((post) => Card(
            color: Theme.of(context).colorScheme.surface,
            child: ListTile(
              title: Text((post['caption'] ?? 'فيديو بدون وصف').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('المشاهدات: ${post['view_count']}  •  المكتملة: ${post['completion_count']}'),
              trailing: Text('${((post['total_watch_ms'] as num).toDouble() / 60000).toStringAsFixed(1)} د', style: const TextStyle(color: accent)),
            ),
          )),
        ]);
      },
    ),
  );
}

class _AnalyticsTile extends StatelessWidget {
  const _AnalyticsTile({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14)),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: accent),
      const SizedBox(height: 6),
      Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white60)),
    ]),
  );
}

class AdminGemTopupsPage extends StatefulWidget {
  const AdminGemTopupsPage({super.key});
  @override
  State<AdminGemTopupsPage> createState() => _AdminGemTopupsPageState();
}

class _AdminGemTopupsPageState extends State<AdminGemTopupsPage> {
  late Future<List<Map<String, dynamic>>> _requests;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _requests = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client.from('gem_topup_requests')
      .select('id,user_id,provider,amount_minor,currency,gems_requested,provider_reference,created_at')
      .eq('status','pending').order('created_at',ascending: true);
    return List<Map<String,dynamic>>.from(rows);
  }

  Future<void> _review(Map<String,dynamic> item, bool approve) async {
    final id=item['id'].toString();
    if(_busy.contains(id)) return;
    setState(()=>_busy.add(id));
    try {
      await Supabase.instance.client.rpc('review_gem_topup_request',params:{
        'p_request_id':id,'p_approve':approve,
      });
      if(!mounted)return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text(approve?'تم تأكيد الشحن وإضافة 💎 إلى المحفظة':'تم رفض طلب الشحن'),
      ));
      setState(()=>_requests=_load());
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تنفيذ المراجعة: $e')));
    } finally {
      if(mounted)setState(()=>_busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('مراجعة طلبات الشحن')),
    body:FutureBuilder<List<Map<String,dynamic>>>(
      future:_requests,
      builder:(context,snapshot){
        if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return Center(child:Text('تعذر تحميل الطلبات: ${snapshot.error}'));
        final rows=snapshot.data??[];
        if(rows.isEmpty)return const Center(child:Text('لا توجد طلبات شحن معلّقة'));
        return ListView.builder(
          padding:const EdgeInsets.all(12),itemCount:rows.length,
          itemBuilder:(context,index){
            final item=rows[index];final id=item['id'].toString();final busy=_busy.contains(id);
            final provider=switch(item['provider']){
              'mastercard'=>'Mastercard','qi_card'=>'Qi Card','google_play'=>'Google Play',
              'zain_iraq'=>'Zain Iraq','asiacell'=>'Asiacell','korek'=>'Korek',_=>'Other',
            };
            return Card(child:Padding(
              padding:const EdgeInsets.all(12),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text("${item['gems_requested']} 💎 • ${item['amount_minor']} ${item['currency']}",
                  style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
                const SizedBox(height:5),
                Text('الطريقة: $provider'),
                Text("معرّف المستخدم: ${item['user_id']}"),
                if(item['provider_reference']!=null)Text("مرجع الدفع: ${item['provider_reference']}"),
                const SizedBox(height:10),
                Row(children:[
                  Expanded(child:FilledButton(
                    onPressed:busy?null:()=>_review(item,true),
                    child:const Text('تأكيد الدفع وإضافة 💎'),
                  )),
                  const SizedBox(width:8),
                  Expanded(child:OutlinedButton(
                    onPressed:busy?null:()=>_review(item,false),
                    child:const Text('رفض'),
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

class AdminReviewPage extends StatefulWidget {
  const AdminReviewPage({super.key});
  @override
  State<AdminReviewPage> createState() => _AdminReviewPageState();
}

class _AdminReviewPageState extends State<AdminReviewPage> {
  late Future<List<Map<String, dynamic>>> _pending;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _pending = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client.from('posts')
      .select('id, author_id, caption, media_path, created_at')
      .eq('moderation_status', 'pending')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _review(Map<String, dynamic> post, String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('posts')
        .update({'moderation_status': status}).eq('id', post['id']);
      if (status == 'rejected' && post['media_path'] != null) {
        try {
          await Supabase.instance.client.storage.from('vedoro-videos')
            .remove([post['media_path'].toString()]);
        } catch (_) {}
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status == 'approved' ? 'تمت الموافقة ونشر الفيديو 💜' : 'تم رفض الفيديو')),
      );
      setState(() => _pending = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تنفيذ المراجعة: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مراجعة المنشورات')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _pending,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: accent));
        }
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الطلبات: ${snapshot.error}'));
        final posts = snapshot.data ?? [];
        if (posts.isEmpty) return const Center(child: Text('ماكو فيديوهات بانتظار المراجعة حالياً'));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            return Card(
              color: Theme.of(context).colorScheme.surface,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text((post['caption'] ?? '').toString().isEmpty ? 'فيديو بدون وصف' : post['caption'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('صاحب المنشور: ${post['author_id']}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: FilledButton(
                      onPressed: _busy ? null : () => _review(post, 'approved'),
                      style: FilledButton.styleFrom(backgroundColor: Colors.green.shade700),
                      child: const Text('موافقة ونشر'),
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: OutlinedButton(
                      onPressed: _busy ? null : () => _review(post, 'rejected'),
                      child: const Text('رفض'),
                    )),
                  ]),
                ]),
              ),
            );
          },
        );
      },
    ),
  );
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    Text(label, style: const TextStyle(color: Colors.white54)),
  ]);
}

class SimplePage extends StatelessWidget {
  const SimplePage({super.key, required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('VEDORO', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 27, letterSpacing: 2)),
        const SizedBox(height: 28),
        Icon(icon, size: 68, color: accent),
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.6)),
      ]),
    ),
  );
}