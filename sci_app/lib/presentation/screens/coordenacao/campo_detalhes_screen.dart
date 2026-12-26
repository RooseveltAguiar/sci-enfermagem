import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../data/models/usuario_model.dart';
import '../../../data/repositories/usuarios_repository.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/campos_provider.dart';
import '../../widgets/logout_button.dart';

class _TurnoComHorarioOpcao {
  final String id;
  final String tipo;
  final String rotulo;

  const _TurnoComHorarioOpcao({
    required this.id,
    required this.tipo,
    required this.rotulo,
  });
}

class CampoDetalhesScreen extends ConsumerStatefulWidget {
  final String campoId;
  final String? campoNome;

  const CampoDetalhesScreen({
    super.key,
    required this.campoId,
    this.campoNome,
  });

  @override
  ConsumerState<CampoDetalhesScreen> createState() => _CampoDetalhesScreenState();
}

class _CampoDetalhesScreenState extends ConsumerState<CampoDetalhesScreen> {
  bool _loading = true;
  String? _erroCarregamento;
  String _nomeCampo = '';
  String _enderecoCampo = '';
  String? _professorId;
  String _professorResponsavel = 'Não atribuído';
  String? _supervisorId;
  String _supervisorCampo = 'Não atribuído';
  List<Map<String, dynamic>> _alunos = [];

  @override
  void initState() {
    super.initState();
    _carregarDadosCampo();
  }

  String _formatarTurnoNome(String tipo) {
    switch (tipo.toLowerCase().trim()) {
      case 'manha':
        return 'Manhã';
      case 'tarde':
        return 'Tarde';
      case 'noite':
        return 'Noite';
      case 'plantao_12h':
        return 'Plantão 12h';
      default:
        return tipo.isNotEmpty
            ? '${tipo[0].toUpperCase()}${tipo.substring(1)}'
            : 'Manhã';
    }
  }

  String _formatarHoraCurta(String raw) {
    final s = raw.trim();
    if (s.length >= 5) return s.substring(0, 5);
    return s;
  }

  String _formatarDiasSemana(List<int> dias) {
    const ordemSemana = [1, 2, 3, 4, 5, 6, 0];
    const nomes = {
      0: 'dom',
      1: 'seg',
      2: 'ter',
      3: 'qua',
      4: 'qui',
      5: 'sex',
      6: 'sáb',
    };
    final unicos = dias.toSet();
    final ordenados = ordemSemana.where(unicos.contains).toList();
    if (ordenados.isEmpty) return '';

    final posicoes = ordenados.map((d) => ordemSemana.indexOf(d)).toList();
    bool ehContiguo = posicoes.length >= 3;
    for (int i = 1; i < posicoes.length; i++) {
      if (posicoes[i] != posicoes[i - 1] + 1) {
        ehContiguo = false;
        break;
      }
    }
    if (ehContiguo) {
      return '${nomes[ordenados.first]} a ${nomes[ordenados.last]}';
    }
    return ordenados.map((d) => nomes[d] ?? '').where((s) => s.isNotEmpty).join(', ');
  }

  String _montarRotuloTurno(String tipo, List<Map<String, dynamic>> horarios) {
    final nome = _formatarTurnoNome(tipo);
    final dias = <int>[];
    final pares = <String>{};
    String primeiroInicio = '';
    String primeiroFim = '';

    for (final h in horarios) {
      final diaRaw = h['dia_semana'];
      final dia = diaRaw is num ? diaRaw.toInt() : int.tryParse(diaRaw?.toString() ?? '');
      if (dia != null && dia >= 0 && dia <= 6) {
        dias.add(dia);
      }
      final ini = _formatarHoraCurta((h['hora_inicio'] ?? '').toString());
      final fim = _formatarHoraCurta((h['hora_fim'] ?? '').toString());
      if (ini.isNotEmpty || fim.isNotEmpty) {
        final par = '$ini–$fim';
        pares.add(par);
        if (primeiroInicio.isEmpty) {
          primeiroInicio = ini;
          primeiroFim = fim;
        }
      }
    }

    final diasTxt = _formatarDiasSemana(dias);
    final horarioTxt = pares.length == 1
        ? '$primeiroInicio–$primeiroFim'
        : 'horários variam por dia';

    if (diasTxt.isEmpty) return '$nome · $horarioTxt';
    return '$nome · $diasTxt · $horarioTxt';
  }

  int? _calcularDiasRestantes(dynamic dataFim) {
    if (dataFim != null && dataFim.toString().trim().isNotEmpty) {
      try {
        final fim = DateTime.parse(dataFim.toString());
        final diff = fim.difference(DateTime.now()).inDays;
        return diff > 0 ? diff : 0;
      } catch (_) {}
    }
    return null;
  }

  Future<void> _carregarDadosCampo() async {
    setState(() {
      _loading = true;
      _erroCarregamento = null;
    });
    try {
      final supabase = ref.read(supabaseClientProvider);
      final respService = ref.read(responsaveisCampoServiceProvider);

      // 1. Dados do Campo
      final campoRes = await supabase
          .from('campos_estagio')
          .select()
          .eq('id', widget.campoId)
          .maybeSingle();

      if (campoRes == null) {
        _erroCarregamento = 'Não foi possível carregar o campo.';
        return;
      }

      _nomeCampo = (campoRes['nome'] ?? widget.campoNome ?? '').toString().trim();
      if (_nomeCampo.isEmpty) {
        _nomeCampo = 'Campo de Estágio';
      }
      final enderecoRaw = (campoRes['endereco'] ?? '').toString().trim();
      _enderecoCampo = enderecoRaw.isNotEmpty ? enderecoRaw : 'Endereço não cadastrado';

      // 2. Carrega responsáveis atuais do campo
      final resp = await respService.carregarResponsaveis(widget.campoId);
      _professorId = resp.professorId;
      _professorResponsavel = resp.professorNome;
      _supervisorId = resp.supervisorId;
      _supervisorCampo = resp.supervisorNome;

      // 3. Frequência real por aluno via vw_percentual_frequencia
      final Map<String, ({int presencas, int total})> freqPorAluno = {};
      try {
        final freqRows = await supabase
            .from('vw_percentual_frequencia')
            .select('aluno_id, presencas_confirmadas, total_registros')
            .eq('campo_id', widget.campoId);
        for (final r in (freqRows as List)) {
          final row = Map<String, dynamic>.from(r as Map);
          final aId = (row['aluno_id'] ?? '').toString();
          if (aId.isEmpty) continue;
          final pres = (row['presencas_confirmadas'] as num?)?.toInt() ?? 0;
          final tot = (row['total_registros'] as num?)?.toInt() ?? 0;
          final prev = freqPorAluno[aId] ?? (presencas: 0, total: 0);
          freqPorAluno[aId] = (presencas: prev.presencas + pres, total: prev.total + tot);
        }
      } catch (_) {}

      // 4. Alunos Alocados no Campo (fonte única: alocacoes_alunos — 1 linha por alocação)
      final listaAlunos = <Map<String, dynamic>>[];

      final alocacoesRes = await supabase
          .from('alocacoes_alunos')
          .select('*, usuarios:aluno_id(id, nome, cpf, email), turnos:turno_id(tipo)')
          .eq('campo_id', widget.campoId)
          .isFilter('deleted_at', null);

      for (final row in (alocacoesRes as List)) {
        final usr = row['usuarios'] as Map<String, dynamic>?;
        final trn = row['turnos'] as Map<String, dynamic>?;
        final aId = (row['aluno_id'] ?? usr?['id'] ?? '').toString();
        if (aId.isNotEmpty) {
          final dtInicioStr = row['data_inicio']?.toString() ?? '';
          final turnoStr = _formatarTurnoNome(trn?['tipo'] ?? row['turno'] ?? 'manha');
          final freqStats = freqPorAluno[aId];
          final double? freqPct = (freqStats != null && freqStats.total > 0)
              ? (freqStats.presencas / freqStats.total) * 100.0
              : null;

          listaAlunos.add({
            'alocacao_id': row['id']?.toString() ?? '',
            'aluno_id': aId,
            'nome': usr?['nome'] ?? row['aluno_nome'] ?? 'Aluno',
            'data_inicio': dtInicioStr,
            'data_fim': row['data_fim']?.toString(),
            'dias_restantes': _calcularDiasRestantes(row['data_fim']),
            'frequencia': freqPct != null ? '${freqPct.toStringAsFixed(1)}%' : 'Sem registros',
            'frequencia_valor': freqPct,
            'turno': turnoStr,
          });
        }
      }

      _alunos = listaAlunos;
    } catch (_) {
      _erroCarregamento = 'Não foi possível carregar o campo.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _salvarAlocacao({
    required String alunoId,
    required String alunoNome,
    required String turnoId,
    required DateTime dataInicio,
    DateTime? dataFim,
  }) async {
    final supabase = ref.read(supabaseClientProvider);
    final coordId = supabase.auth.currentUser?.id;
    if (coordId == null || coordId.isEmpty) {
      throw Exception('Sua sessão expirou. Entre novamente.');
    }

    if (turnoId.isEmpty) {
      throw Exception('Selecione um turno com horários cadastrados.');
    }

    final dataInicioStr = DateFormat('yyyy-MM-dd').format(dataInicio);
    final dataFimStr = dataFim != null ? DateFormat('yyyy-MM-dd').format(dataFim) : null;

    // Insere na tabela oficial alocacoes_alunos (fonte única)
    try {
      await supabase.from('alocacoes_alunos').insert({
        'aluno_id': alunoId,
        'campo_id': widget.campoId,
        'turno_id': turnoId,
        'data_inicio': dataInicioStr,
        'data_fim': ?dataFimStr,
        'created_by': coordId,
      });
    } on PostgrestException catch (e) {
      final cleaned = e.message.replaceFirst(RegExp(r'^SCI:\s*'), '').trim();
      throw Exception(cleaned.isNotEmpty ? cleaned : e.message);
    }

    if (mounted) {
      ref.invalidate(resumoCamposCoordProvider);
    }

    await _carregarDadosCampo();
  }

  Future<void> _desalocarAluno(Map<String, dynamic> aluno) async {
    final nome = aluno['nome']?.toString() ?? 'o aluno';
    final alocId = aluno['alocacao_id']?.toString() ?? '';

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.person_remove, color: Colors.red),
            SizedBox(width: 8),
            Text('Desalocar Aluno'),
          ],
        ),
        content: Text(
          'Deseja remover a alocação de "$nome" deste campo de estágio?\n\n'
          'O aluno não estará mais vinculado a este campo para registro de frequências.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmar Desalocação'),
          ),
        ],
      ),
    );

    if (confirmou != true) return;

    setState(() => _loading = true);
    try {
      final supabase = ref.read(supabaseClientProvider);

      if (alocId.isEmpty) {
        throw Exception('ID da alocação inválido.');
      }

      await supabase
          .from('alocacoes_alunos')
          .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', alocId);

      if (mounted) {
        ref.invalidate(resumoCamposCoordProvider);
      }

      setState(() {
        _alunos.removeWhere((a) => a['alocacao_id'] == alocId);
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Aluno "$nome" desalocado com sucesso.'),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao desalocar: $e')),
        );
      }
    } finally {
      await _carregarDadosCampo();
    }
  }

  Future<void> _abrirModalAlocarAluno() async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    List<UsuarioModel> alunos;
    List<_TurnoComHorarioOpcao> turnosDisponiveis = [];
    try {
      final supabase = ref.read(supabaseClientProvider);
      final repo = UsuariosRepository(supabase);
      alunos = await repo.listarUsuariosPorPerfil('aluno');

      final turnosRaw = await supabase
          .from('turnos')
          .select('id, tipo, turnos_horarios(dia_semana, hora_inicio, hora_fim)')
          .eq('campo_id', widget.campoId)
          .eq('ativo', true)
          .isFilter('deleted_at', null)
          .isFilter('turnos_horarios.deleted_at', null);

      for (final raw in (turnosRaw as List)) {
        final tMap = Map<String, dynamic>.from(raw as Map);
        final tId = (tMap['id'] ?? '').toString();
        final tTipo = (tMap['tipo'] ?? '').toString();
        final horariosRaw = tMap['turnos_horarios'] as List? ?? const [];
        final horariosVigentes = horariosRaw
            .map((h) => Map<String, dynamic>.from(h as Map))
            .where((h) => h['deleted_at'] == null)
            .toList();
        if (tId.isNotEmpty && horariosVigentes.isNotEmpty) {
          turnosDisponiveis.add(
            _TurnoComHorarioOpcao(
              id: tId,
              tipo: tTipo,
              rotulo: _montarRotuloTurno(tTipo, horariosVigentes),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar alunos ou turnos: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!mounted) return;

    if (alunos.isEmpty) {
      scaffoldMessenger.showSnackBar(
        const SnackBar(content: Text('Nenhum aluno cadastrado.')),
      );
      return;
    }

    String? alunoSelecionadoId = alunos.first.id;
    String? turnoSelecionadoId =
        turnosDisponiveis.isNotEmpty ? turnosDisponiveis.first.id : null;
    DateTime dataInicio = DateTime.now();
    DateTime? dataFim;
    bool definindoDataFim = false;
    bool salvando = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B6B45).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.person_add_alt_1, color: Color(0xFF1B6B45), size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Alocar Aluno no Campo',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Defina o aluno e o turno de estágio',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Selecione o Aluno *',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: alunoSelecionadoId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: alunos.map((aluno) {
                        final jaAlocado = _alunos.any((a) => a['aluno_id'] == aluno.id);
                        return DropdownMenuItem<String>(
                          value: aluno.id,
                          child: Text(
                            '${aluno.nome}${jaAlocado ? " (Já alocado)" : ""}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: jaAlocado ? Colors.grey.shade600 : Colors.black87,
                              fontWeight: jaAlocado ? FontWeight.normal : FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setDialogState(() => alunoSelecionadoId = val);
                      },
                    ),

                    const SizedBox(height: 16),

                    const Text(
                      'Turno de Estágio *',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    if (turnosDisponiveis.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade300),
                        ),
                        child: Text(
                          'Este campo não tem turno com dias e horários. Edite o campo e cadastre os turnos antes de alocar.',
                          style: TextStyle(
                            color: Colors.amber.shade900,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: turnoSelecionadoId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: turnosDisponiveis
                            .map(
                              (t) => DropdownMenuItem<String>(
                                value: t.id,
                                child: Text(
                                  t.rotulo,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => turnoSelecionadoId = val);
                          }
                        },
                      ),

                    const SizedBox(height: 16),

                    const Text(
                      'Data de Início do Estágio *',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        alignment: Alignment.centerLeft,
                      ),
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(DateFormat('dd/MM/yyyy').format(dataInicio)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: dataInicio,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            dataInicio = picked;
                            if (dataFim != null && dataFim!.isBefore(dataInicio)) {
                              dataFim = dataInicio.add(const Duration(days: 42));
                            }
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 16),

                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Definir previsão de conclusão', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      value: definindoDataFim,
                      onChanged: (val) {
                        setDialogState(() {
                          definindoDataFim = val ?? false;
                          if (definindoDataFim && dataFim == null) {
                            dataFim = dataInicio.add(const Duration(days: 42));
                          }
                        });
                      },
                    ),

                    if (definindoDataFim) ...[
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          alignment: Alignment.centerLeft,
                        ),
                        icon: const Icon(Icons.event, size: 18),
                        label: Text(
                          dataFim != null
                              ? DateFormat('dd/MM/yyyy').format(dataFim!)
                              : 'Escolher data de conclusão',
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: dataFim ?? dataInicio.add(const Duration(days: 42)),
                            firstDate: dataInicio,
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setDialogState(() => dataFim = picked);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: salvando ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1B6B45),
                ),
                icon: salvando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check, size: 18),
                label: Text(salvando ? 'Alocando...' : 'Confirmar Alocação'),
                onPressed: salvando || alunoSelecionadoId == null || turnoSelecionadoId == null
                    ? null
                    : () async {
                        setDialogState(() => salvando = true);
                        try {
                          final alunoEscolhido = alunos.firstWhere((a) => a.id == alunoSelecionadoId);
                          await _salvarAlocacao(
                            alunoId: alunoEscolhido.id,
                            alunoNome: alunoEscolhido.nome,
                            turnoId: turnoSelecionadoId!,
                            dataInicio: dataInicio,
                            dataFim: definindoDataFim ? dataFim : null,
                          );

                          if (ctx.mounted) Navigator.of(ctx).pop();

                          if (mounted) {
                            scaffoldMessenger.showSnackBar(
                              SnackBar(
                                content: Text('Aluno "${alunoEscolhido.nome}" alocado com sucesso!'),
                                backgroundColor: const Color(0xFF1B6B45),
                              ),
                            );
                          }
                        } catch (e) {
                          setDialogState(() => salvando = false);
                          final msg = e
                              .toString()
                              .replaceFirst(RegExp(r'^Exception:\s*'), '')
                              .replaceFirst(RegExp(r'^SCI:\s*'), '')
                              .trim();
                          if (mounted) {
                            scaffoldMessenger.showSnackBar(
                              SnackBar(
                                content: Text('Erro ao alocar aluno: $msg'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _selecionarProfissional({required bool isProfessor}) async {
    final respService = ref.read(responsaveisCampoServiceProvider);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final opcoes = isProfessor
        ? await respService.listarProfissionaisPorPerfil('professor')
        : await respService.listarProfissionaisPorPerfil('supervisor');

    if (!mounted) return;

    String? selecionadoId = isProfessor ? _professorId : _supervisorId;
    if (selecionadoId == null || !opcoes.any((o) => o.id == selecionadoId)) {
      selecionadoId = opcoes.isNotEmpty ? opcoes.first.id : null;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                Icon(
                  isProfessor ? Icons.school : Icons.badge,
                  color: isProfessor ? Colors.blue.shade700 : Colors.teal.shade700,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isProfessor
                        ? 'Escolher Professor Responsável'
                        : 'Escolher Supervisor do Campo',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: opcoes.isEmpty
                  ? Text(
                      isProfessor
                          ? 'Nenhum usuário com perfil Professor encontrado. Cadastre um professor na aba Usuários.'
                          : 'Nenhum usuário com perfil Supervisor encontrado. Cadastre um supervisor na aba Usuários.',
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isProfessor
                              ? 'Selecione qual professor ficará responsável por acompanhar este campo de estágio:'
                              : 'Selecione qual supervisor ficará responsável por validar presenças e atividades neste campo:',
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: selecionadoId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: isProfessor ? 'Professor Responsável' : 'Supervisor do Campo',
                            border: const OutlineInputBorder(),
                          ),
                          items: opcoes
                              .map((op) => DropdownMenuItem<String>(
                                    value: op.id,
                                    child: Text(
                                      op.nome,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            setDialogState(() {
                              selecionadoId = val;
                            });
                          },
                        ),
                      ],
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              if (opcoes.isNotEmpty)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1B6B45),
                  ),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Salvar Escolha'),
                  onPressed: () async {
                    if (selecionadoId == null) return;
                    final escolhido = opcoes.firstWhere((o) => o.id == selecionadoId);
                    Navigator.of(ctx).pop();

                    try {
                      await respService.salvarResponsaveis(
                        campoId: widget.campoId,
                        professorId: isProfessor ? escolhido.id : _professorId,
                        professorNome: isProfessor ? escolhido.nome : _professorResponsavel,
                        supervisorId: !isProfessor ? escolhido.id : _supervisorId,
                        supervisorNome: !isProfessor ? escolhido.nome : _supervisorCampo,
                      );

                      if (mounted) {
                        setState(() {
                          if (isProfessor) {
                            _professorId = escolhido.id;
                            _professorResponsavel = escolhido.nome;
                          } else {
                            _supervisorId = escolhido.id;
                            _supervisorCampo = escolhido.nome;
                          }
                        });
                        scaffoldMessenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              isProfessor
                                  ? 'Professor responsável atualizado para ${escolhido.nome}!'
                                  : 'Supervisor do campo atualizado para ${escolhido.nome}!',
                            ),
                            backgroundColor: const Color(0xFF1B6B45),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        scaffoldMessenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Erro ao salvar responsável: ${e.toString().replaceAll('Exception: ', '')}',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  String _formatDtStr(String dtStr) {
    try {
      final dt = DateTime.parse(dtStr);
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    } catch (_) {
      return dtStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do Campo'),
        actions: const [
          LogoutButton(),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Carregando campo...'))
          : _erroCarregamento != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 52, color: Colors.red),
                        const SizedBox(height: 12),
                        Text(
                          _erroCarregamento!,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _carregarDadosCampo,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tentar de novo'),
                        ),
                      ],
                    ),
                  ),
                )
              : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Card Principal do Campo
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.teal.shade50,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.local_hospital, color: Colors.teal.shade800, size: 28),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _nomeCampo,
                                      style: theme.textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _enderecoCampo,
                                      style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 28),

                          // Professores e Supervisores Responsáveis
                          _buildResponsavelRow(
                            icon: Icons.school,
                            titulo: 'Professor Responsável',
                            nome: _professorResponsavel,
                            corIcone: Colors.blue.shade700,
                            onAlterar: () => _selecionarProfissional(isProfessor: true),
                          ),
                          const SizedBox(height: 12),
                          _buildResponsavelRow(
                            icon: Icons.badge,
                            titulo: 'Supervisor do Campo',
                            nome: _supervisorCampo,
                            corIcone: Colors.teal.shade700,
                            onAlterar: () => _selecionarProfissional(isProfessor: false),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Cabeçalho da Seção de Alunos com o Botão "+ Alocar Aluno"
                  Builder(
                    builder: (context) {
                      final alunosDistintos = _alunos
                          .map((a) => (a['aluno_id'] ?? '').toString())
                          .where((id) => id.isNotEmpty)
                          .toSet()
                          .length;
                      final totalAlocacoes = _alunos.length;
                      final chipTexto = totalAlocacoes > alunosDistintos
                          ? '$alunosDistintos alunos, $totalAlocacoes alocações'
                          : '$alunosDistintos ativos';

                      return Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          Text(
                            'Alunos Alocados ($alunosDistintos)',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B6B45),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                icon: const Icon(Icons.person_add_alt_1, size: 18),
                                label: const Text('Alocar Aluno'),
                                onPressed: _abrirModalAlocarAluno,
                              ),
                              const SizedBox(width: 8),
                              Chip(
                                label: Text(chipTexto),
                                backgroundColor: Colors.teal.shade50,
                                labelStyle: TextStyle(color: Colors.teal.shade900, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 14),

                  if (_alunos.isEmpty)
                    Card(
                      elevation: 0,
                      color: Colors.grey.shade50,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.group_off_outlined, size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text(
                                'Nenhum aluno alocado neste campo.',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Clique em "Alocar Aluno" para vincular um aluno e definir seu turno de estágio.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B6B45),
                                ),
                                icon: const Icon(Icons.person_add, size: 18),
                                label: const Text('Alocar Aluno Agora'),
                                onPressed: _abrirModalAlocarAluno,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    // Lista de Alunos no Campo
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _alunos.length,
                      separatorBuilder: (ctx, idx) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final aluno = _alunos[index];
                        final nome = aluno['nome']?.toString() ?? 'Aluno';
                        final dataInicioRaw = aluno['data_inicio']?.toString() ?? '';
                        final dataInicio = dataInicioRaw.isNotEmpty
                            ? _formatDtStr(dataInicioRaw)
                            : 'Não informada';
                        final int? diasRestantes = aluno['dias_restantes'] as int?;
                        final conclusaoTexto = diasRestantes != null
                            ? '$diasRestantes dias restantes'
                            : 'Sem data de término';
                        final freq = aluno['frequencia']?.toString() ?? 'Sem registros';
                        final double? freqValor = aluno['frequencia_valor'] as double?;
                        final turno = aluno['turno']?.toString() ?? 'Manhã';
                        final isRisco = freqValor != null && freqValor < 75.0;
                        final semRegistros = freqValor == null;

                        return Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isRisco ? Colors.red.shade200 : Colors.grey.shade200,
                              width: 1,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            leading: CircleAvatar(
                              backgroundColor: isRisco ? Colors.red.shade100 : Colors.teal.shade100,
                              child: Text(
                                nome.isNotEmpty ? nome.substring(0, 1) : 'A',
                                style: TextStyle(
                                  color: isRisco ? Colors.red.shade900 : Colors.teal.shade900,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(nome, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('• Início do Estágio: $dataInicio ($turno)'),
                                  Text(
                                    '• Conclusão: $conclusaoTexto',
                                    style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.teal),
                                  ),
                                ],
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: semRegistros
                                            ? Colors.grey.shade100
                                            : (isRisco ? Colors.red.shade50 : Colors.green.shade50),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: semRegistros
                                              ? Colors.grey.shade300
                                              : (isRisco ? Colors.red.shade200 : Colors.green.shade200),
                                        ),
                                      ),
                                      child: Text(
                                        freq,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: semRegistros
                                              ? Colors.grey.shade700
                                              : (isRisco ? Colors.red.shade900 : Colors.green.shade900),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text('Ver detalhes >', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                  ],
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.person_remove_outlined, color: Colors.redAccent, size: 20),
                                  tooltip: 'Desalocar aluno',
                                  onPressed: () => _desalocarAluno(aluno),
                                ),
                              ],
                            ),
                            onTap: () => _exibirFichaAlunoModal(context, aluno),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildResponsavelRow({
    required IconData icon,
    required String titulo,
    required String nome,
    required Color corIcone,
    required VoidCallback onAlterar,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onAlterar,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
        child: Row(
          children: [
            Icon(icon, size: 22, color: corIcone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                  Text(nome, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: onAlterar,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Escolher', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  void _exibirFichaAlunoModal(BuildContext context, Map<String, dynamic> aluno) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.teal.shade100,
                  child: Text(
                    aluno['nome']?.toString().substring(0, 1) ?? 'A',
                    style: TextStyle(fontSize: 22, color: Colors.teal.shade900, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(aluno['nome']?.toString() ?? 'Aluno', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('Alocado em $_nomeCampo', style: TextStyle(fontSize: 12, color: Colors.teal.shade800)),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 32),
            const Text('Informações Detalhadas de Estágio', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _buildModalItem(Icons.local_hospital, 'Campo Atual', _nomeCampo),
            _buildModalItem(Icons.school, 'Professor Responsável', _professorResponsavel),
            _buildModalItem(Icons.badge, 'Supervisor Local', _supervisorCampo),
            _buildModalItem(Icons.schedule, 'Turno Alocado', aluno['turno']?.toString() ?? 'Manhã'),
            _buildModalItem(
              Icons.calendar_today,
              'Início do Estágio',
              (aluno['data_inicio']?.toString() ?? '').isNotEmpty
                  ? _formatDtStr(aluno['data_inicio']!.toString())
                  : 'Não informada',
            ),
            _buildModalItem(
              Icons.timer,
              'Previsão de Conclusão',
              aluno['dias_restantes'] != null
                  ? '${aluno['dias_restantes']} dias restantes'
                  : 'Sem data de término',
            ),
            _buildModalItem(
              Icons.bar_chart,
              'Frequência Acumulada',
              aluno['frequencia']?.toString() ?? 'Sem registros',
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.person_remove),
                label: const Text('Desalocar Aluno deste Campo'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _desalocarAluno(aluno);
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildModalItem(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.teal),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54)),
              Text(subtitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}
