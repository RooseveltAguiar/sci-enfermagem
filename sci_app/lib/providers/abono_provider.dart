import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_provider.dart';

class AbonoNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref ref;

  AbonoNotifier(this.ref) : super(const AsyncData(null));

  Future<void> solicitarAbono({
    required String frequenciaId,
    required String justificativa,
    File? documento,
    Uint8List? documentoBytes,
    String? nomeArquivo,
  }) async {
    state = const AsyncLoading();
    try {
      final supabase = ref.read(supabaseClientProvider);

      final bool usarBytes = documentoBytes != null && nomeArquivo != null;
      if (!usarBytes && documento == null) {
        throw Exception('Anexe um documento comprovante.');
      }

      final String nomeOriginal = usarBytes ? nomeArquivo : p.basename(documento!.path);
      final String extensao = p.extension(nomeOriginal).toLowerCase();
      final String fileName = '${DateTime.now().millisecondsSinceEpoch}$extensao';
      final String filePath = '${supabase.auth.currentUser!.id}/$fileName';

      String mimeType = 'application/octet-stream';
      if (extensao == '.pdf') mimeType = 'application/pdf';
      if (extensao == '.png') mimeType = 'image/png';
      if (extensao == '.jpg' || extensao == '.jpeg') mimeType = 'image/jpeg';

      final int tamanhoBytes;
      if (usarBytes) {
        await supabase.storage.from('documentos-abono').uploadBinary(
              filePath,
              documentoBytes,
              fileOptions: FileOptions(contentType: mimeType),
            );
        tamanhoBytes = documentoBytes.length;
      } else {
        await supabase.storage.from('documentos-abono').upload(filePath, documento!);
        tamanhoBytes = await documento.length();
      }

      try {
        await supabase.rpc('fn_registrar_abono', params: {
          'p_frequencia_id': frequenciaId,
          'p_justificativa': justificativa,
          'p_nome_arquivo': nomeOriginal,
          'p_caminho_referencia': filePath,
          'p_mime_type': mimeType,
          'p_tamanho_bytes': tamanhoBytes,
        });
      } catch (e) {
        await supabase.storage.from('documentos-abono').remove([filePath]);
        if (e is PostgrestException) {
          final cleaned = e.message.replaceFirst(RegExp(r'^SCI:\s*'), '').trim();
          throw Exception(cleaned.isNotEmpty ? cleaned : e.message);
        }
        final raw = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        final cleaned = raw.replaceFirst(RegExp(r'^SCI:\s*'), '').trim();
        throw Exception(cleaned.isNotEmpty ? cleaned : raw);
      }

      state = const AsyncData(null);
    } catch (e, stack) {
      state = AsyncError(e, stack);
      rethrow;
    }
  }
}

final abonoProvider = StateNotifierProvider<AbonoNotifier, AsyncValue<void>>((ref) {
  return AbonoNotifier(ref);
});

class AnexoAbonoInfo {
  final String abonoId;
  final String justificativa;
  final String? nomeArquivo;
  final String? caminhoReferencia;
  final String? mimeType;
  final String? signedUrl;

  AnexoAbonoInfo({
    required this.abonoId,
    required this.justificativa,
    this.nomeArquivo,
    this.caminhoReferencia,
    this.mimeType,
    this.signedUrl,
  });

  bool get temDocumento =>
      caminhoReferencia != null && signedUrl != null && nomeArquivo != null;
}

final anexoAbonoProvider = FutureProvider.family<AnexoAbonoInfo?, String>((ref, frequenciaId) async {
  final supabase = ref.read(supabaseClientProvider);

  final abonoResponse = await supabase
      .from('abonos')
      .select('id, justificativa')
      .eq('frequencia_id', frequenciaId)
      .limit(1);

  final List abonoList = abonoResponse as List;
  if (abonoList.isEmpty) return null;
  final abono = abonoList.first;
  final String abonoId = abono['id'];
  final String justificativa = abono['justificativa'] ?? '';

  final docResponse = await supabase
      .from('documentos_abono')
      .select('*')
      .eq('abono_id', abonoId)
      .limit(1);

  final List docList = docResponse as List;
  if (docList.isEmpty) {
    return AnexoAbonoInfo(
      abonoId: abonoId,
      justificativa: justificativa,
    );
  }
  final doc = docList.first;
  final String caminho = doc['caminho_referencia'];
  final String nomeArquivo = doc['nome_arquivo'];
  final String mimeType = doc['mime_type'] ?? 'application/octet-stream';

  final String signedUrl = await supabase.storage
      .from('documentos-abono')
      .createSignedUrl(caminho, 3600);

  return AnexoAbonoInfo(
    abonoId: abonoId,
    justificativa: justificativa,
    nomeArquivo: nomeArquivo,
    caminhoReferencia: caminho,
    mimeType: mimeType,
    signedUrl: signedUrl,
  );
});
