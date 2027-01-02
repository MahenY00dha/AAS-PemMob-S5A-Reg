import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'downloader.dart';

void toast(BuildContext c, String text) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginState();
}

class _LoginState extends State<LoginPage> {
  final email = TextEditingController(), password = TextEditingController();
  bool busy = false;

  Future<void> login() async {
    setState(() => busy = true);
    try {
      await Supabase.instance.client.auth.signInWithPassword(
          email: email.text.trim(), password: password.text);
    } catch (e) {
      if (mounted) toast(context, 'Gagal masuk: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(spacing: 14, children: [
              const Icon(Icons.download_for_offline, size: 72),
              TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(hintText: 'Email')),
              TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(hintText: 'Password')),
              FilledButton(
                  onPressed: busy ? null : login,
                  child: Text(busy ? 'Sebentar...' : 'Masuk')),
            ]),
          ),
        ),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomeState();
}

class _HomeState extends State<HomePage> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: tab, children: [
          const DownloadPage(),
          tab == 1 ? const LibraryPage() : const SizedBox(),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              Text(auth.currentUser?.email ?? ''),
              OutlinedButton(
                  onPressed: auth.signOut, child: const Text('Keluar')),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.black,
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.search), label: 'Unduh'),
          NavigationDestination(
              icon: Icon(Icons.video_library_outlined), label: 'Putar'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
        ],
      ),
    );
  }
}

class DownloadPage extends StatefulWidget {
  const DownloadPage({super.key});
  @override
  State<DownloadPage> createState() => _DownloadState();
}

class _DownloadState extends State<DownloadPage> {
  final link = TextEditingController();
  Media? media;
  bool mp3 = false, busy = false;
  String? quality;
  String status = '';
  double? progress;

  Future<void> run(Future<void> Function() job) async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      progress = null;
      status = 'Memproses';
    });
    try {
      await job();
    } catch (e) {
      if (mounted) toast(context, 'Gagal: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  void search() => run(() async {
        setState(() => media = null);
        final result = await Media.load(link.text.trim());
        media = result;
        quality = null;
      });

  void save() => run(() async {
        await media!.download(mp3, quality!, (p, s) {
          if (mounted) {
            setState(() {
              progress = p;
              status = s;
            });
          }
        });
        if (mounted) toast(context, 'Selesai, cek tab Putar');
      });

  @override
  Widget build(BuildContext context) {
    final m = media;
    final options = mp3
        ? ['70k', '128k', '160k', '320k']
        : m?.videos.keys.toList() ?? <String>[];
    return ListView(padding: const EdgeInsets.all(20), children: [
      const SizedBox(height: 40),
      TextField(
        controller: link,
        enabled: !busy,
        onSubmitted: (_) => search(),
        decoration: InputDecoration(
          hintText: 'Tempel link YouTube',
          suffixIcon: IconButton.filled(
              onPressed: busy ? null : search, icon: const Icon(Icons.search)),
        ),
      ),
      const SizedBox(height: 20),
      if (m != null) ...[
        Image.network(m.video.thumbnails.highResUrl,
            height: 190, fit: BoxFit.cover),
        const SizedBox(height: 10),
        Text(m.video.title),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('MP4')),
            ButtonSegment(value: true, label: Text('MP3')),
          ],
          selected: {mp3},
          onSelectionChanged: busy
              ? null
              : (s) => setState(() {
                    mp3 = s.first;
                    quality = null;
                  }),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final q in options)
            ChoiceChip(
              label: Text(q),
              selected: quality == q,
              onSelected: busy ? null : (_) => setState(() => quality = q),
            ),
        ]),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: busy || quality == null ? null : save,
          icon: const Icon(Icons.download),
          label: const Text('Download'),
        ),
      ],
      if (busy) ...[
        const SizedBox(height: 16),
        LinearProgressIndicator(value: progress),
        const SizedBox(height: 6),
        Text(status),
      ],
    ]);
  }
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryState();
}

class _LibraryState extends State<LibraryPage> {
  List<File> files = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final list = (await downloadDir()).listSync().whereType<File>().toList();
    if (mounted) setState(() => files = list);
  }

  @override
  Widget build(BuildContext context) => files.isEmpty
      ? const Center(child: Text('Belum ada unduhan'))
      : ListView(children: [
          for (final f in files)
            ListTile(
              leading: Icon(
                  f.path.endsWith('.mp3') ? Icons.music_note : Icons.movie),
              title: Text(f.uri.pathSegments.last),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => PlayerPage(f))),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await f.delete();
                  await load();
                },
              ),
            ),
        ]);
}

class PlayerPage extends StatefulWidget {
  const PlayerPage(this.file, {super.key});
  final File file;
  @override
  State<PlayerPage> createState() => _PlayerState();
}

class _PlayerState extends State<PlayerPage> {
  late final VideoPlayerController player =
      VideoPlayerController.file(widget.file);

  @override
  void initState() {
    super.initState();
    player.initialize().then((_) {
      if (mounted) player.play();
    });
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.file.uri.pathSegments.last)),
        body: ValueListenableBuilder(
          valueListenable: player,
          builder: (_, v, _) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.file.path.endsWith('.mp3'))
                  const Icon(Icons.music_note, size: 140)
                else if (v.isInitialized)
                  Flexible(
                      child: AspectRatio(
                          aspectRatio: v.aspectRatio,
                          child: VideoPlayer(player))),
                VideoProgressIndicator(player,
                    allowScrubbing: true, padding: const EdgeInsets.all(20)),
                IconButton.filled(
                  iconSize: 40,
                  onPressed: () => v.isPlaying ? player.pause() : player.play(),
                  icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
              ]),
        ),
      );
}
