import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart';

final limiarFrequenciaProvider = FutureProvider.autoDispose<double>((ref) async {
  final supabase = ref.read(supabaseClientProvider);
  if (supabase.auth.currentUser == null) return 75.0;

  final row = await supabase
      .from('configuracoes')
      .select('valor')
      .eq('chave', 'freq_limiar_pct')
      .isFilter('escopo_id', null)
      .isFilter('deleted_at', null)
      .maybeSingle();

  if (row == null || row['valor'] == null) {
    throw Exception('Configuração freq_limiar_pct não encontrada no banco.');
  }

  final parsed = double.tryParse(row['valor'].toString().trim());
  if (parsed == null) {
    throw Exception('Valor inválido para freq_limiar_pct: ${row['valor']}');
  }
  return parsed.clamp(50.0, 100.0);
});
