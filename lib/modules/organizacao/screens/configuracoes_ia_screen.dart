import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entities/categoria.dart';
import '../../../domain/entities/configuracao_ia.dart';
import '../../../domain/repositories/configuracao_ia_repository.dart';
import '../../../shared/layout/tela_larga.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../organizacao_shell.dart';

/// Gestão › Configurações da IA: instruções e documentos que a Trev.ia lê
/// para responder sobre a categoria. Só a Organização vê e grava.
class ConfiguracoesIaScreen extends StatelessWidget {
  const ConfiguracoesIaScreen({super.key});

  @override
  Widget build(BuildContext context) => ComOrg(
    builder: (context, o) => _Editor(key: ValueKey(o.categoria), categoria: o.categoria),
  );
}

class _Editor extends StatefulWidget {
  final Categoria categoria;
  const _Editor({super.key, required this.categoria});

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final _instrucoes = TextEditingController();
  List<DocumentoIa> _documentos = [];
  StreamSubscription<ConfiguracaoIa>? _sub;
  bool _carregado = false;
  bool _alterado = false;
  bool _salvando = false;
  DateTime? _atualizadoEm;

  ConfiguracaoIaRepository get _repo => context.read<ConfiguracaoIaRepository>();

  @override
  void initState() {
    super.initState();
    _sub = _repo.observar(widget.categoria.temporadaId).listen((c) {
      if (_alterado) return;
      setState(() {
        _instrucoes.text = c.instrucoes;
        _documentos = [...c.documentos];
        _atualizadoEm = c.atualizadoEm;
        _carregado = true;
      });
    });
    _instrucoes.addListener(() {
      if (_carregado && !_alterado) setState(() => _alterado = true);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _instrucoes.dispose();
    super.dispose();
  }

  ConfiguracaoIa get _atual => ConfiguracaoIa(instrucoes: _instrucoes.text.trim(), documentos: _documentos);

  Future<void> _salvar() async {
    final c = _atual;
    final problema = c.problema;
    final mensageiro = ScaffoldMessenger.of(context);
    if (problema != null) {
      mensageiro.showSnackBar(SnackBar(content: Text(problema)));
      return;
    }
    setState(() => _salvando = true);
    try {
      await _repo.salvar(widget.categoria.temporadaId, c);
      if (!mounted) return;
      setState(() => _alterado = false);
      mensageiro.showSnackBar(
        const SnackBar(content: Text('Salvo. A Trev.ia passa a usar em até 5 minutos.')),
      );
    } catch (_) {
      mensageiro.showSnackBar(const SnackBar(content: Text('Não foi possível salvar. Tente de novo.')));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _editarDocumento([int? indice]) async {
    final doc = await showDialog<DocumentoIa>(
      context: context,
      builder: (_) => _DialogoDocumento(inicial: indice == null ? null : _documentos[indice]),
    );
    if (doc == null) return;
    setState(() {
      if (indice == null) {
        _documentos = [..._documentos, doc];
      } else {
        _documentos = [..._documentos]..[indice] = doc;
      }
      _alterado = true;
    });
  }

  void _remover(int i) => setState(() {
    _documentos = [..._documentos]..removeAt(i);
    _alterado = true;
  });

  @override
  Widget build(BuildContext context) {
    final c = _atual;
    return ListView(
      padding: TelaLarga.margens(context),
      children: [
        CabecalhoTela('Configurações da IA', subtitulo: 'Trev.ia · ${widget.categoria.nome}'),
        const SizedBox(height: AppSpacing.md),
        const _Aviso(),
        const SizedBox(height: AppSpacing.lg),
        const TituloSecao('Instruções'),
        Text(
          'Como a Trev.ia deve responder: tom, lembretes, o que destacar. Ela segue estas orientações '
          'sem sair do assunto do campeonato.',
          style: AppTextStyles.pequeno,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _instrucoes,
          enabled: _carregado,
          minLines: 4,
          maxLines: 12,
          maxLength: ConfiguracaoIa.limiteInstrucoes,
          decoration: const InputDecoration(
            hintText: 'Ex.: Sempre lembre que o cartão deve ser pago até 24 h antes do próximo jogo.',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            const Expanded(child: TituloSecao('Documentos')),
            Text('${_documentos.length}/${ConfiguracaoIa.limiteDocumentos}', style: AppTextStyles.pequeno),
          ],
        ),
        Text(
          'Perguntas frequentes, locais, premiação, prazos, interpretações de regras… Cole o texto ou '
          'use um link do Google Docs (compartilhado como "qualquer pessoa com o link: leitor").',
          style: AppTextStyles.pequeno,
        ),
        const SizedBox(height: AppSpacing.sm),
        Cartao(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              if (_documentos.isEmpty)
                const ListTile(title: Text('Nenhum documento ainda.', style: AppTextStyles.corpo)),
              for (var i = 0; i < _documentos.length; i++)
                ListTile(
                  leading: Icon(
                    _documentos[i].ehGoogleDoc ? Icons.link_rounded : Icons.description_outlined,
                    color: AppColors.verde,
                  ),
                  title: Text(_documentos[i].titulo, style: AppTextStyles.rotulo),
                  subtitle: Text(
                    _documentos[i].ehGoogleDoc ? 'Google Docs' : '${_documentos[i].caracteres} caracteres',
                    style: AppTextStyles.pequeno,
                  ),
                  onTap: () => _editarDocumento(i),
                  trailing: IconButton(
                    tooltip: 'Remover ${_documentos[i].titulo}',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => _remover(i),
                  ),
                ),
              if (_documentos.length < ConfiguracaoIa.limiteDocumentos)
                ListTile(
                  leading: const Icon(Icons.add_rounded, color: AppColors.verde),
                  title: const Text('Adicionar documento', style: AppTextStyles.rotulo),
                  onTap: _carregado ? () => _editarDocumento() : null,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Textos colados: ${c.caracteresColados} de ${ConfiguracaoIa.limiteTextoTotal} caracteres.',
          style: AppTextStyles.pequeno,
        ),
        if (_atualizadoEm != null)
          Text('Última alteração salva: ${_data(_atualizadoEm!)}', style: AppTextStyles.pequeno),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: _alterado && !_salvando ? _salvar : null,
          child: Text(_salvando ? 'Salvando…' : 'Salvar configurações'),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }

  static String _data(DateTime d) {
    String dois(int n) => n.toString().padLeft(2, '0');
    final l = d.toLocal();
    return '${dois(l.day)}/${dois(l.month)}/${l.year} ${dois(l.hour)}:${dois(l.minute)}';
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(color: AppColors.amareloSuave, borderRadius: BorderRadius.circular(12)),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_open_rounded, size: 18, color: Color(0xFF5C4300)),
        SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'Tudo aqui é público: a Trev.ia pode repetir qualquer trecho para quem perguntar. '
            'Não coloque telefones, CPF, valores internos, senhas ou chaves.',
            style: TextStyle(fontFamily: 'OpenSans', fontSize: 13, height: 1.4, color: Color(0xFF5C4300)),
          ),
        ),
      ],
    ),
  );
}

class _DialogoDocumento extends StatefulWidget {
  final DocumentoIa? inicial;
  const _DialogoDocumento({this.inicial});

  @override
  State<_DialogoDocumento> createState() => _DialogoDocumentoState();
}

class _DialogoDocumentoState extends State<_DialogoDocumento> {
  late final _titulo = TextEditingController(text: widget.inicial?.titulo ?? '');
  late final _texto = TextEditingController(text: widget.inicial?.texto ?? '');
  late final _link = TextEditingController(
    text: widget.inicial?.googleDoc == null ? '' : 'https://docs.google.com/document/d/${widget.inicial!.googleDoc}/edit',
  );
  late bool _googleDoc = widget.inicial?.ehGoogleDoc ?? false;
  String? _erro;

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    _link.dispose();
    super.dispose();
  }

  void _confirmar() {
    final titulo = _titulo.text.trim();
    if (titulo.isEmpty) return setState(() => _erro = 'Dê um título ao documento.');
    if (_googleDoc) {
      final id = DocumentoIa.idDoGoogleDoc(_link.text);
      if (id == null) return setState(() => _erro = 'Cole o link de um documento do Google Docs.');
      Navigator.of(context).pop(DocumentoIa(titulo: titulo, googleDoc: id));
    } else {
      final texto = _texto.text.trim();
      if (texto.isEmpty) return setState(() => _erro = 'Cole o texto do documento.');
      Navigator.of(context).pop(DocumentoIa(titulo: titulo, texto: texto));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.inicial == null ? 'Novo documento' : 'Editar documento'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titulo,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Título', hintText: 'Ex.: Perguntas frequentes'),
            ),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Colar texto'), icon: Icon(Icons.description_outlined)),
                ButtonSegment(value: true, label: Text('Google Docs'), icon: Icon(Icons.link_rounded)),
              ],
              selected: {_googleDoc},
              onSelectionChanged: (s) => setState(() => _googleDoc = s.first),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_googleDoc)
              TextField(
                controller: _link,
                decoration: const InputDecoration(
                  labelText: 'Link do documento',
                  hintText: 'https://docs.google.com/document/d/…/edit',
                  helperText: 'Compartilhe como "qualquer pessoa com o link: leitor".',
                ),
              )
            else
              TextField(
                controller: _texto,
                minLines: 6,
                maxLines: 14,
                maxLength: ConfiguracaoIa.limiteTextoDocumento,
                decoration: const InputDecoration(labelText: 'Texto', border: OutlineInputBorder()),
              ),
            if (_erro != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_erro!, style: const TextStyle(color: AppColors.vermelho)),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
      FilledButton(onPressed: _confirmar, child: const Text('Confirmar')),
    ],
  );
}
