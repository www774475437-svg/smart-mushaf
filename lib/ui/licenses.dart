import 'package:flutter/material.dart' hide Icon;

import 'package:url_launcher/url_launcher.dart';

import 'browse_kit.dart';
import 'common.dart';

/// The makers of the speech models and the other open works inside the app, with their
/// licences. Written in English, as the licences themselves are.
class LicensesScreen extends StatelessWidget {
  const LicensesScreen({super.key});

  static const _items = <(String, String, String, String)>[
    (
      'صورة الكعبة في صفحة الجوائز — The Kaaba during Hajj',
      'Creative Commons Attribution-ShareAlike 4.0 (CC BY-SA 4.0)',
      'Photograph by Adli Wahid, shown in the prizes page. Changes were made: it was cropped and edited. The edited picture is under the same licence: creativecommons.org/licenses/by-sa/4.0',
      'commons.wikimedia.org/wiki/File:The_Kaaba_during_Hajj.jpg'
    ),
    (
      'Tarteel AI — whisper-base-ar-quran, whisper-tiny-ar-quran',
      'Apache License 2.0',
      'Speech recognition models for Quran recitation by Tarteel AI, fine-tuned from OpenAI Whisper. Used unchanged for the optional checking models.',
      'huggingface.co/tarteel-ai'
    ),
    (
      'OpenAI Whisper',
      'MIT License',
      'The base model of the Tarteel AI models. Copyright (c) 2022 OpenAI.',
      'github.com/openai/whisper'
    ),
    (
      'Reinjin — Pelafalan Huruf Hijaiyah',
      'Academic Free License 3.0 (AFL-3.0)',
      'Recordings of the Arabic letters with fathah, kasrah and dammah, read by students of Pondok Tahfidz Yanbu\'ul Qur\'an Menawan, Kudus. One voice was chosen; the clips were trimmed, levelled and re-encoded, and are heard in the letters lessons.',
      'huggingface.co/datasets/Reinjin/Pelafalan_Huruf_Hijaiyah'
    ),
    (
      'Abdou — quran-asr-tiny',
      'MIT License',
      'A small streaming model for Quran recitation. The model inside this app was further trained by us on recordings of everyday reciters.',
      'huggingface.co/Abdou/quran-asr-tiny'
    ),
    (
      'mohammed — fastconformer-quran-ar',
      'Creative Commons Attribution 4.0 (CC BY 4.0)',
      'A Quran recitation model with diacritics, based on NVIDIA FastConformer. Used unchanged; converted to ONNX.',
      'huggingface.co/mohammed/fastconformer-quran-ar'
    ),
    (
      'NVIDIA NeMo — FastConformer',
      'Apache License 2.0 / CC BY 4.0',
      'The architecture and base checkpoints of the FastConformer model.',
      'github.com/NVIDIA/NeMo'
    ),
    (
      'sherpa-onnx (k2-fsa)',
      'Apache License 2.0',
      'The engine that runs the speech models on the phone, without internet.',
      'github.com/k2-fsa/sherpa-onnx'
    ),
    (
      'RetaSy — Quranic Audio Dataset',
      'See the dataset page',
      'Crowdsourced recitations by non-Arabic speakers, used to train our model.',
      'huggingface.co/datasets/RetaSy/quranic_audio_dataset'
    ),
    (
      'Tanzil — Quran text',
      'Creative Commons Attribution 3.0',
      'The plain Quran text used for search and comparison. Copyright (c) Tanzil Project.',
      'tanzil.net'
    ),
    (
      'King Fahd Glorious Quran Printing Complex',
      'Provided by the Complex',
      'The mushaf fonts and page layout (Uthmanic Hafs, QCF).',
      'qurancomplex.gov.sa'
    ),
    (
      'EveryAyah and MP3Quran',
      'Recitations provided by their sites',
      'The recitations are streamed or downloaded from these sites.',
      'everyayah.com · mp3quran.net'
    ),
  ];

  static const _mit = 'Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated '
      'documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights '
      'to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to '
      'whom the Software is furnished to do so, subject to the following conditions:\n\n'
      'The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\n'
      'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE '
      'WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR '
      'COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, '
      'ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';

  static const _apache = 'Licensed under the Apache License, Version 2.0 (the "License"); you may not use these works except in compliance '
      'with the License. You may obtain a copy of the License at\n\nhttp://www.apache.org/licenses/LICENSE-2.0\n\n'
      'Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an '
      '"AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific '
      'language governing permissions and limitations under the License.';

  static const _cc = 'You are free to share and adapt the material for any purpose, even commercially, as long as you give appropriate '
      'credit, provide a link to the licence, and indicate if changes were made.\n\nhttps://creativecommons.org/licenses/by/4.0/';

  @override
  Widget build(BuildContext context) {
    final soft = isDark(context) ? Colors.white70 : const Color(0xFF5A5448);
    Widget text(String title, String body) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 8),
              Text(body, style: TextStyle(fontSize: 12.5, height: 1.55, color: soft)),
            ]),
          ),
        );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        appBar: GlassAppBar(title: const Text('Licenses')),
        body: ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 20), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text('This app is built on the open work of others. We thank them, and list their licences here.', style: TextStyle(fontSize: 13.5, height: 1.5, color: soft)),
          ),
          for (final it in _items)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SoftCard(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it.$1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1.35)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    child: Text(it.$2, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: brownOf(context))),
                  ),
                  const SizedBox(height: 8),
                  Text(it.$3, style: TextStyle(fontSize: 13, height: 1.5, color: soft)),
                  const SizedBox(height: 4),
                  // the work's own page opens with a tap
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: it.$4.contains(' ') ? null : () => launchUrl(Uri.parse('https://${it.$4}'), mode: LaunchMode.externalApplication).catchError((_) => false),
                    child: Text(it.$4, style: TextStyle(fontSize: 12, color: soft.withValues(alpha: 0.8), decoration: it.$4.contains(' ') ? null : TextDecoration.underline, decorationColor: soft.withValues(alpha: 0.35))),
                  ),
                ]),
              ),
            ),
          text('MIT License', _mit),
          text('Apache License 2.0', _apache),
          text('Creative Commons Attribution 4.0', _cc),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: OutlinedButton.icon(
              onPressed: () => showLicensePage(context: context, applicationName: 'Tibyan Al-Quran'),
              icon: const Icon(Sf.article_outlined),
              label: const Text('Open-source packages'),
            ),
          ),
        ]),
      ),
    );
  }
}
