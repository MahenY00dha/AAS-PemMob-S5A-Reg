import 'dart:io';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

Future<Directory> downloadDir() async {
  final base = await getApplicationDocumentsDirectory();
  return Directory('${base.path}/unduhan').create(recursive: true);
}

class Media {
  Media(this.video, this.manifest);
  final Video video;
  final StreamManifest manifest;

  static Future<Media> load(String url) async {
    final yt = YoutubeExplode();
    try {
      final video = await yt.videos.get(url);
      return Media(video, await yt.videos.streams.getManifest(video.id));
    } finally {
      yt.close();
    }
  }

  Map<String, VideoOnlyStreamInfo> get videos {
    final out = <String, VideoOnlyStreamInfo>{};
    for (final q in ['360p', '480p', '720p', '1080p']) {
      final found = manifest.videoOnly.where((s) =>
          s.container == StreamContainer.mp4 &&
          s.videoCodec.startsWith('avc1') &&
          s.qualityLabel.startsWith(q));
      if (found.isNotEmpty) out[q] = found.first;
    }
    return out;
  }

  Future<void> download(bool mp3, String quality,
      void Function(double?, String) onProgress) async {
    final yt = YoutubeExplode();
    final tmp = await (await getTemporaryDirectory()).createTemp();

    Future<String> fetch(StreamInfo info, String file, String label) async {
      final sink = File('${tmp.path}/$file').openWrite();
      var got = 0;
      try {
        await sink.addStream(yt.videos.streams.get(info).map((chunk) {
          got += chunk.length;
          onProgress(got / info.size.totalBytes, label);
          return chunk;
        }));
      } finally {
        await sink.close();
      }
      return '${tmp.path}/$file';
    }

    try {
      final audios = manifest.audioOnly
          .where((s) => s.container == StreamContainer.mp4)
          .toList()
        ..sort((a, b) =>
            a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
      final videoPath = mp3
          ? null
          : await fetch(videos[quality]!, 'v.mp4', 'Download video');
      final audioPath = await fetch(audios.last, 'a.m4a', 'Download audio');

      final safe = video.title.replaceAll(RegExp(r'[\\/:*?"<>|%]'), '_');
      final name = String.fromCharCodes(safe.runes.take(50));
      final out =
          '${(await downloadDir()).path}/$name ($quality).${mp3 ? 'mp3' : 'mp4'}';

      onProgress(null, mp3 ? 'Mengubah ke MP3' : 'Menggabungkan');
      final session = await FFmpegKit.executeWithArguments([
        '-y',
        if (videoPath != null) ...['-i', videoPath],
        '-i', audioPath,
        if (mp3)
          ...['-vn', '-c:a', 'libmp3lame', '-b:a', quality]
        else
          ...['-map', '0:v', '-map', '1:a', '-c', 'copy'],
        out,
      ]);
      if (!ReturnCode.isSuccess(await session.getReturnCode())) {
        throw Exception('FFmpeg gagal memproses file');
      }

      try {
        await Supabase.instance.client.from('downloads').insert({
          'url': video.url,
          'title': video.title,
          'format': mp3 ? 'mp3' : 'mp4',
          'quality': quality,
        });
      } catch (_) {
        // Riwayat gagal disimpan tidak membatalkan unduhan.
      }
    } finally {
      yt.close();
      await tmp.delete(recursive: true);
    }
  }
}
