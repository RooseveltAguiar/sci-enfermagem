import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_provider.dart';

String? formatarTimestampFortaleza(String? raw) {
  if (raw == null) return null;
  final texto = raw.trim();
  if (texto.isEmpty || !texto.contains(':')) return null;

  final parsed = DateTime.tryParse(texto);
  if (parsed == null) return null;

  final temTimezone =
      RegExp(r'(Z|z|[+-]\d{2}(:?\d{2})?)$').hasMatch(texto);
  final dt =
      temTimezone ? parsed.toUtc().subtract(const Duration(hours: 3)) : parsed;

  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final y = dt.year.toString().padLeft(4, '0');
  final h = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  final s = dt.second.toString().padLeft(2, '0');
  return '$d/$m/$y $h:$min:$s';
}

class Frequencia {
  final String id;
  final String alunoId;
  final String? alunoNome;
  final String? campoNome;
  final String? turnoDescricao;
  final String dataRegistro;
  final String status;
  final double? lat;
  final double? lng;
  final bool gpsDisponivel;
  final double? distanciaMetros;
  final bool mockLocationDetectado;
  final double? velocidadeMs;

  // Campos de saída / check-out (Sprint 10)
  final double? latSaida;
  final double? lngSaida;
  final String? timestampEntradaCliente;
  final String? timestampSaidaCliente;
  final String? timestampServidor;
  final String? timestampSaidaServidor;
  final bool gpsSaidaDisponivel;
  final double? distanciaSaidaMetros;
  final bool mockLocationSaidaDetectado;
  final double? velocidadeSaidaMs;
  final double? altitudeSaidaMetros;
  final double? horasTrabalhadas;
  final int? nivelConfiancaGpsSaida;

  Frequencia({
    required this.id,
    required this.alunoId,
    this.alunoNome,
    this.campoNome,
    this.turnoDescricao,
    required this.dataRegistro,
    required this.status,
    this.lat,
    this.lng,
    required this.gpsDisponivel,
    this.distanciaMetros,
    required this.mockLocationDetectado,
    this.velocidadeMs,
    this.latSaida,
    this.lngSaida,
    this.timestampEntradaCliente,
    this.timestampSaidaCliente,
    this.timestampServidor,
    this.timestampSaidaServidor,
    this.gpsSaidaDisponivel = false,
    this.distanciaSaidaMetros,
    this.mockLocationSaidaDetectado = false,
    this.velocidadeSaidaMs,
    this.altitudeSaidaMetros,
    this.horasTrabalhadas,
    this.nivelConfiancaGpsSaida,
  });

  factory Frequencia.fromJson(Map<String, dynamic> json) {
    return Frequencia(
      id: json['id'],
      alunoId: json['aluno_id'] ?? json['usuario_id'] ?? '',
      alunoNome: json['nome_aluno'] ?? (json['usuarios'] != null ? json['usuarios']['nome'] : null),
      campoNome: json['nome_campo'] ?? (json['alocacoes_alunos']?['campos_estagio']?['nome']),
      turnoDescricao: json['turno_descricao'] ?? (json['turnos']?['tipo'] ?? json['turnos']?['descricao']),
      dataRegistro: json['data_registro'],
      status: json['status'],
      lat: json['lat_registro'] != null ? (json['lat_registro'] as num).toDouble() : null,
      lng: json['lng_registro'] != null ? (json['lng_registro'] as num).toDouble() : null,
      gpsDisponivel: json['gps_disponivel'] ?? false,
      distanciaMetros: json['distancia_metros'] != null ? (json['distancia_metros'] as num).toDouble() : null,
      mockLocationDetectado: json['mock_location_detectado'] ?? false,
      velocidadeMs: json['velocidade_ms'] != null ? (json['velocidade_ms'] as num).toDouble() : null,
      latSaida: json['lat_saida'] != null ? (json['lat_saida'] as num).toDouble() : null,
      lngSaida: json['lng_saida'] != null ? (json['lng_saida'] as num).toDouble() : null,
      timestampEntradaCliente: (json['timestamp_entrada_cliente'] ?? json['timestamp_cliente'] ?? json['timestamp_servidor'])?.toString(),
      timestampSaidaCliente: (json['timestamp_saida_cliente'] ?? json['timestamp_saida_servidor'])?.toString(),
      timestampServidor: json['timestamp_servidor']?.toString(),
      timestampSaidaServidor: json['timestamp_saida_servidor']?.toString(),
      gpsSaidaDisponivel: json['gps_saida_disponivel'] ?? false,
      distanciaSaidaMetros: json['distancia_saida_metros'] != null ? (json['distancia_saida_metros'] as num).toDouble() : null,
      mockLocationSaidaDetectado: json['mock_location_saida_detectado'] ?? false,
      velocidadeSaidaMs: json['velocidade_saida_ms'] != null ? (json['velocidade_saida_ms'] as num).toDouble() : null,
      altitudeSaidaMetros: json['altitude_saida_metros'] != null ? (json['altitude_saida_metros'] as num).toDouble() : null,
      horasTrabalhadas: json['horas_trabalhadas'] != null ? (json['horas_trabalhadas'] as num).toDouble() : null,
      nivelConfiancaGpsSaida: json['nivel_confianca_gps_saida'] != null ? (json['nivel_confianca_gps_saida'] as num).toInt() : null,
    );
  }
}

enum StatusJornada { semCheckin, emCampo, aguardandoCheckout, finalizado }

class EstadoJornadaHoje {
  final StatusJornada status;
  final Frequencia? frequenciaAtual;
  final DateTime? horaEntrada;
  final DateTime? horaSaida;
  final double horasEmCampo;

  const EstadoJornadaHoje({
    required this.status,
    this.frequenciaAtual,
    this.horaEntrada,
    this.horaSaida,
    this.horasEmCampo = 0.0,
  });
}

class FrequenciaNotifier extends StateNotifier<AsyncValue<List<Frequencia>>> {
  final Ref ref;

  FrequenciaNotifier(this.ref) : super(const AsyncValue.loading());

  Future<void> loadPendentesValidacao() async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      if (supabase.auth.currentUser == null) {
        state = const AsyncValue.data([]);
        return;
      }
      final response = await supabase
          .from('frequencias')
          .select('*, usuarios!frequencias_aluno_id_fkey(nome), alocacoes_alunos(campos_estagio(nome)), turnos(tipo)')
          .eq('status', 'pendente_validacao')
          .isFilter('deleted_at', null)
          .order('data_registro', ascending: false);

      final List<Frequencia> frequencias = (response as List).map((json) => Frequencia.fromJson(json)).toList();
      state = AsyncValue.data(frequencias);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> loadPendentesRatificacao() async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      if (supabase.auth.currentUser == null) {
        state = const AsyncValue.data([]);
        return;
      }
      final response = await supabase
          .from('frequencias')
          .select('*, usuarios!frequencias_aluno_id_fkey(nome), alocacoes_alunos(campos_estagio(nome)), turnos(tipo)')
          .eq('status', 'abonado_pend_ratificacao')
          .isFilter('deleted_at', null)
          .order('data_registro', ascending: false);

      final List<Frequencia> frequencias = (response as List).map((json) => Frequencia.fromJson(json)).toList();
      state = AsyncValue.data(frequencias);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> loadHistoricoAluno() async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id;

      if (userId == null || userId.trim().isEmpty) {
        state = const AsyncValue.data([]);
        return;
      }

      final response = await supabase
          .from('frequencias')
          .select('*, usuarios!frequencias_aluno_id_fkey(nome), alocacoes_alunos(campos_estagio(nome)), turnos(tipo)')
          .eq('aluno_id', userId)
          .isFilter('deleted_at', null)
          .order('data_registro', ascending: false);

      final List<Frequencia> frequencias = (response as List).map((json) => Frequencia.fromJson(json)).toList();
      state = AsyncValue.data(frequencias);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> validarFrequencia(String id) async {
    try {
      await _atualizarStatus(id, 'validado');
      _removerDaLista(id);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> rejeitarFrequencia(String id, String justificativa) async {
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.rpc(
        'fn_rejeitar_frequencia',
        params: {
          'p_frequencia_id': id,
          'p_justificativa': justificativa.trim(),
        },
      );
      _removerDaLista(id);
      ref.invalidate(pendentesValidacaoProvider);
      ref.invalidate(faltasAlunoProvider);
      ref.invalidate(historicoAlunoProvider);
      ref.invalidate(frequenciaHojeProvider);
      ref.invalidate(auditoriaFrequenciaProvider(id));
      ref.invalidate(frequenciaDetalheProvider(id));
    } on PostgrestException catch (e) {
      final cleaned = e.message.replaceFirst(RegExp(r'^SCI:\s*'), '').trim();
      throw Exception(cleaned.isNotEmpty ? cleaned : e.message);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> ratificarAbono(String id) async {
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.rpc(
        'fn_ratificar_abono',
        params: {
          'p_frequencia_id': id,
          'p_decisao': 'ratificado',
        },
      );
      _removerDaLista(id);
    } on PostgrestException catch (e) {
      final cleaned = e.message.replaceFirst(RegExp(r'^SCI:\s*'), '').trim();
      throw Exception(cleaned.isNotEmpty ? cleaned : e.message);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> recusarAbono(String id, String justificativa) async {
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.rpc(
        'fn_ratificar_abono',
        params: {
          'p_frequencia_id': id,
          'p_decisao': 'recusado',
          'p_justificativa': justificativa.trim(),
        },
      );
      _removerDaLista(id);
    } on PostgrestException catch (e) {
      final cleaned = e.message.replaceFirst(RegExp(r'^SCI:\s*'), '').trim();
      throw Exception(cleaned.isNotEmpty ? cleaned : e.message);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> registrarCheckout({
    required String frequenciaId,
    double? latSaida,
    double? lngSaida,
    required bool gpsSaidaDisponivel,
    double? distanciaSaidaMetros,
    bool mockLocationSaidaDetectado = false,
    double? velocidadeSaidaMs,
    double? altitudeSaidaMetros,
    double? precisaoSaidaMetros,
  }) async {
    final supabase = ref.read(supabaseClientProvider);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    try {
      await supabase.rpc(
        'fn_registrar_checkout',
        params: {
          'p_frequencia_id': frequenciaId,
          'p_gps_disponivel': gpsSaidaDisponivel,
          'p_lat': gpsSaidaDisponivel ? latSaida : null,
          'p_lng': gpsSaidaDisponivel ? lngSaida : null,
          'p_distancia_metros': distanciaSaidaMetros,
          'p_precisao_metros': precisaoSaidaMetros,
          'p_mock_location': mockLocationSaidaDetectado,
          'p_velocidade_ms': velocidadeSaidaMs,
          'p_altitude_metros': altitudeSaidaMetros,
          'p_timestamp_cliente': nowIso,
        },
      );
    } on PostgrestException catch (e) {
      final cleaned = e.message.replaceFirst(RegExp(r'^SCI:\s*'), '').trim();
      throw Exception(cleaned.isNotEmpty ? cleaned : e.message);
    }

    await loadHistoricoAluno();
  }

  Future<void> _atualizarStatus(String id, String status) async {
    final supabase = ref.read(supabaseClientProvider);
    await supabase.from('frequencias').update({'status': status}).eq('id', id);
  }

  void _removerDaLista(String id) {
    if (state.hasValue) {
      final atual = state.value!;
      state = AsyncValue.data(atual.where((f) => f.id != id).toList());
    }
  }
}

EstadoJornadaHoje _montarEstadoJornada(
  Map<String, dynamic> response, {
  bool forcarEmCampo = false,
}) {
  final freq = Frequencia.fromJson(response);
  final hasCheckout = !forcarEmCampo &&
      (freq.latSaida != null ||
          freq.timestampSaidaCliente != null ||
          freq.timestampSaidaServidor != null);

  DateTime? horaEntrada;
  if (freq.timestampEntradaCliente != null) {
    horaEntrada = DateTime.tryParse(freq.timestampEntradaCliente!)?.toLocal();
  }

  DateTime? horaSaida;
  if (freq.timestampSaidaCliente != null) {
    horaSaida = DateTime.tryParse(freq.timestampSaidaCliente!)?.toLocal();
  }

  final now = DateTime.now();
  double horasEmCampo = 0.0;
  if (hasCheckout && horaEntrada != null && horaSaida != null) {
    horasEmCampo =
        (horaSaida.difference(horaEntrada).inMinutes / 60.0).clamp(0.0, 24.0);
  } else if (horaEntrada != null) {
    horasEmCampo =
        (now.difference(horaEntrada).inMinutes / 60.0).clamp(0.0, 24.0);
  }
  if (freq.horasTrabalhadas != null && freq.horasTrabalhadas! > 0) {
    horasEmCampo = freq.horasTrabalhadas!;
  }

  return EstadoJornadaHoje(
    status: hasCheckout ? StatusJornada.finalizado : StatusJornada.emCampo,
    frequenciaAtual: freq,
    horaEntrada: horaEntrada,
    horaSaida: horaSaida,
    horasEmCampo: horasEmCampo,
  );
}

final frequenciaHojeProvider = FutureProvider.autoDispose<EstadoJornadaHoje>((ref) async {
  final supabase = ref.read(supabaseClientProvider);
  final userId = supabase.auth.currentUser?.id;

  if (userId == null || userId.trim().isEmpty) {
    return const EstadoJornadaHoje(status: StatusJornada.semCheckin);
  }

  const selectFrequencia =
      '*, usuarios!frequencias_aluno_id_fkey(nome), alocacoes_alunos(campos_estagio(nome)), turnos(tipo)';
  final hojeStr = DateTime.now().toIso8601String().split('T').first;

  Future<EstadoJornadaHoje?> buscarJornadaAbertaViaRpc({String? ignorarId}) async {
    try {
      final rpcRes = await supabase.rpc('fn_jornada_aberta_aluno');
      final openId = rpcRes?.toString().trim() ?? '';
      if (openId.isEmpty || openId == ignorarId) return null;

      final row = await supabase
          .from('frequencias')
          .select(selectFrequencia)
          .eq('id', openId)
          .maybeSingle();
      if (row == null) return null;

      return _montarEstadoJornada(
        Map<String, dynamic>.from(row),
        forcarEmCampo: true,
      );
    } catch (_) {
      return null;
    }
  }

  try {
    final rows = await supabase
        .from('frequencias')
        .select(selectFrequencia)
        .eq('aluno_id', userId)
        .eq('data_registro', hojeStr)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .limit(1);

    final list = rows as List;
    if (list.isEmpty) {
      return await buscarJornadaAbertaViaRpc() ??
          const EstadoJornadaHoje(status: StatusJornada.semCheckin);
    }

    final estadoHoje =
        _montarEstadoJornada(Map<String, dynamic>.from(list.first as Map));
    if (estadoHoje.status == StatusJornada.finalizado) {
      final abertaAnterior = await buscarJornadaAbertaViaRpc(
        ignorarId: estadoHoje.frequenciaAtual?.id,
      );
      if (abertaAnterior != null) return abertaAnterior;
    }
    return estadoHoje;
  } catch (_) {
    return const EstadoJornadaHoje(status: StatusJornada.semCheckin);
  }
});

// Providers instanciados
final pendentesValidacaoProvider = StateNotifierProvider<FrequenciaNotifier, AsyncValue<List<Frequencia>>>((ref) {
  final notifier = FrequenciaNotifier(ref);
  notifier.loadPendentesValidacao();
  return notifier;
});

final pendentesRatificacaoProvider = StateNotifierProvider<FrequenciaNotifier, AsyncValue<List<Frequencia>>>((ref) {
  final notifier = FrequenciaNotifier(ref);
  notifier.loadPendentesRatificacao();
  return notifier;
});

final historicoAlunoProvider = StateNotifierProvider<FrequenciaNotifier, AsyncValue<List<Frequencia>>>((ref) {
  final notifier = FrequenciaNotifier(ref);
  notifier.loadHistoricoAluno();
  return notifier;
});

final faltasAlunoProvider =
    FutureProvider.autoDispose.family<List<Frequencia>, String>((ref, alunoId) async {
  final supabase = ref.read(supabaseClientProvider);
  final response = await supabase
      .from('frequencias')
      .select(
          '*, usuarios!frequencias_aluno_id_fkey(nome), alocacoes_alunos(campos_estagio(nome)), turnos(tipo)')
      .eq('aluno_id', alunoId)
      .inFilter('status', const ['ausente', 'rejeitado', 'abonado_pend_ratificacao'])
      .isFilter('deleted_at', null)
      .order('data_registro', ascending: false);

  return (response as List)
      .map((json) => Frequencia.fromJson(Map<String, dynamic>.from(json as Map)))
      .toList();
});

// Provider para trilha de auditoria
final auditoriaFrequenciaProvider = FutureProvider.family<List<dynamic>, String>((ref, frequenciaId) async {
  final supabase = ref.read(supabaseClientProvider);
  
  // 1. Tenta buscar da view vw_trilha_auditoria_frequencia se ela existir no banco
  try {
    final response = await supabase
        .from('vw_trilha_auditoria_frequencia')
        .select('*')
        .eq('frequencia_id', frequenciaId)
        .order('timestamp_alteracao', ascending: true);
    final list = response as List;
    if (list.isNotEmpty) {
      return list;
    }
  } catch (_) {}

  // 2. Fallback: Buscar histórico na tabela 'auditoria_frequencias' caso exista
  try {
    final response = await supabase
        .from('auditoria_frequencias')
        .select('*')
        .eq('frequencia_id', frequenciaId)
        .order('created_at', ascending: true);
    final list = response as List;
    if (list.isNotEmpty) {
      return list.map((e) => {
        'status_novo': e['status'] ?? e['status_novo'] ?? 'pendente_validacao',
        'ator_nome': e['usuario_nome'] ?? e['ator_nome'] ?? 'Sistema',
        'timestamp_alteracao': (e['created_at'] ?? e['timestamp_alteracao'] ?? '').toString(),
      }).toList();
    }
  } catch (_) {}

  // 3. Fallback Resiliente: Reconstruir linha do tempo a partir da tabela 'frequencias'
  try {
    final freqRes = await supabase
        .from('frequencias')
        .select('*, usuarios!frequencias_aluno_id_fkey(nome)')
        .eq('id', frequenciaId)
        .maybeSingle();

    if (freqRes != null) {
      final alunoNome = (freqRes['usuarios'] != null && freqRes['usuarios']['nome'] != null)
          ? freqRes['usuarios']['nome'].toString()
          : 'Aluno';
      final status = (freqRes['status'] ?? 'pendente_validacao').toString();
      final dataReg = (freqRes['data_registro'] ?? freqRes['created_at'] ?? DateTime.now().toString().split(' ').first).toString();
      final tsEntrada = (freqRes['timestamp_servidor'] ?? freqRes['created_at'] ?? dataReg).toString();
      final tsStatus = (freqRes['updated_at'] ?? freqRes['timestamp_servidor'] ?? dataReg).toString();

      final auditList = <Map<String, dynamic>>[
        {
          'status_novo': 'pendente_validacao',
          'ator_nome': alunoNome,
          'timestamp_alteracao': tsEntrada,
        },
      ];

      if (status != 'pendente_validacao') {
        auditList.add({
          'status_novo': status,
          'ator_nome': status == 'validado' ? 'Preceptor / Supervisor' : (status == 'ratificado' ? 'Professor Orientador' : 'Avaliador'),
          'timestamp_alteracao': tsStatus,
        });
      }

      return auditList;
    }
  } catch (_) {}

  return [];
});

// Provider para buscar os detalhes de uma frequência específica (incluindo GPS lat/lng)
final frequenciaDetalheProvider = FutureProvider.family<Frequencia?, String>((ref, id) async {
  final supabase = ref.read(supabaseClientProvider);
  try {
    final response = await supabase
        .from('frequencias')
        .select('*, usuarios!frequencias_aluno_id_fkey(nome), alocacoes_alunos(campos_estagio(nome)), turnos(tipo)')
        .eq('id', id)
        .maybeSingle();

    if (response != null) {
      return Frequencia.fromJson(response);
    }
  } catch (_) {}
  return null;
});

