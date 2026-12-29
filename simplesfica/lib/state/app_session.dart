import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;

import '../data/contas_demo.dart';

import '../data/api_client.dart';
import '../data/auth_api.dart';
import '../data/detalhes_mock.dart';
import '../data/estabelecimentos_mock.dart';
import '../data/token_storage.dart';

import '../models/auth_models.dart';
import '../models/conta_demo.dart';
import '../models/detalhes_estabelecimento.dart';
import '../models/estabelecimento.dart';
import '../models/negocio_demo.dart';
import '../models/oferta.dart';
import '../models/usuario_perfil.dart';

import 'admin_demo_state.dart';

class AppSession extends ChangeNotifier {
  // ==========================================
  // ETAPA 6 - ADMINISTRAÇÃO COMPARTILHADA
  // ==========================================

  // Demo profiles share a sandbox. Each API identity and the guest have their own.
  final _catalogs = <String, _LocalCatalog>{};
  String get _scope => ehModoDemo ? 'demo' : _chaveContaFavoritos;
  _LocalCatalog get _catalog => _catalogs.putIfAbsent(_scope, () {
    final key = _scope;
    final state = AdminDemoState(
      canManage: () => key == _scope && podeAcessarAreaAdmin,
      canSync: (id) =>
          key == _scope &&
          podeAcessarAreaComerciante &&
          _negocios.any((item) => item.id == id),
    )..addListener(_avisarAlteracoes);
    return _LocalCatalog(state);
  });
  AdminDemoState get administracao => _catalog.admin;
  static const demoEnabled =
      kDebugMode && bool.fromEnvironment('ENABLE_DEMO', defaultValue: true);
  int _version = 0;
  int get sessionVersion => _version;
  bool _disposed = false;
  Object? _operation;
  Future<void> _storageTail = Future.value();

  // Serialize reads, writes and clears even when a network call is superseded.
  Future<T> _storage<T>(Future<T> Function() action) {
    final next = _storageTail.then((_) => action());
    _storageTail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _clearCredentials() async {
    final version = _version;
    try {
      await _storage(_tokenStorage.clear);
    } catch (_) {
      if (!_disposed && version == _version) {
        _avisoSessao =
            'Falha ao apagar a sessão local. Verifique o armazenamento seguro.';
        notifyListeners();
      }
    }
  }

  void _invalidate() {
    _version++;
    _operation = null;
    _restaurandoSessao = false;
    _limparEstadoAuthMemoria();
  }

  void _check(int version) {
    if (_disposed || version != _version) {
      throw const ApiException(message: 'Operação de sessão cancelada.');
    }
  }

  late final ApiClient _apiClient;
  late final AuthApi _authApi;
  late final TokenStorage _tokenStorage;

  // Indicates whether this session owns the HTTP client.
  late final bool _ownsApiClient;

  final DateTime Function() _clock;

  AppSession({
    DateTime Function()? clock,
    ApiClient? apiClient,
    http.Client? transport,
    String? baseUrl,
    AuthApi? authApi,
    TokenStorage? tokenStorage,
  }) : _clock = clock ?? DateTime.now {
    _tokenStorage = tokenStorage ?? SecureTokenStorage();

    // The session owns the client only when it creates it.
    _ownsApiClient = apiClient == null;

    _apiClient =
        apiClient ??
        ApiClient(
          client: transport,
          baseUrl: baseUrl,
          tokenProvider: () => token,
          sessionVersion: () => _version,
          allowAuthentication: () => !_disposed && !ehModoDemo,
          onUnauthorized: _tratarNaoAutorizado,
        );

    _authApi = authApi ?? AuthApi(_apiClient);
  }

  ApiClient get apiClient => _apiClient;

  void _avisarAlteracoes() {
    notifyListeners();
  }

  @override
  void dispose() {
    // Cancels the automatic session expiration timer.
    _sessionExpirationTimer?.cancel();
    _sessionExpirationTimer = null;

    _disposed = true;
    _invalidate();
    for (final catalog in _catalogs.values) {
      catalog.admin.removeListener(_avisarAlteracoes);
      catalog.admin.dispose();
    }

    // Closes the HTTP client only if it belongs to this session.
    if (_ownsApiClient) {
      _apiClient.close();
    }

    super.dispose();
  }

  // ==========================================
  // ETAPA 6 - CATÁLOGO PÚBLICO
  // ==========================================

  List<Estabelecimento> get estabelecimentosPublicos {
    final todos = <Estabelecimento>[
      ...estabelecimentosMock,
      ..._negocios.map(_converterEstabelecimento),
    ];

    return List.unmodifiable(
      todos.where(
        (estabelecimento) => administracao.negocioVisivel(estabelecimento.id),
      ),
    );
  }

  bool negocioDisponivelPublicamente(int id) {
    return administracao.negocioVisivel(id);
  }

  bool ehNegocioLocal(int id) {
    return _negocios.any((negocio) => negocio.id == id);
  }

  Estabelecimento? estabelecimentoPorId(int id) {
    for (final estabelecimento in estabelecimentosMock) {
      if (estabelecimento.id == id) {
        return estabelecimento;
      }
    }

    for (final negocio in _negocios) {
      if (negocio.id == id) {
        return _converterEstabelecimento(negocio);
      }
    }

    return null;
  }

  DetalhesEstabelecimento? detalhesPorId(int id) {
    final negocio = negocioPorId(id);

    if (negocio != null) {
      return DetalhesEstabelecimento(
        endereco: negocio.endereco,
        uf: negocio.uf,
        horarios: [negocio.horarios],
        ofertas: negocio.ofertas,
        avaliacoes: const [],
      );
    }

    return detalhesMock[id];
  }

  Estabelecimento _converterEstabelecimento(NegocioDemo negocio) {
    return Estabelecimento(
      id: negocio.id,
      nome: negocio.nome,
      descricao: negocio.descricao,
      categoria: negocio.categoria,
      cidade: negocio.cidade,
      bairro: negocio.bairro,
      telefone: negocio.telefone,
      avaliacao: 0,
      totalAvaliacoes: 0,
      distanciaKm: 0,
      aberto: false,
    );
  }

  // ==========================================
  // ETAPA 4 - CONTAS DEMONSTRATIVAS
  // ==========================================

  TipoAcessoDemo _tipoAcesso = TipoAcessoDemo.visitante;

  TipoAcessoDemo get tipoAcesso => _tipoAcesso;

  bool get ehVisitante => _tipoAcesso == TipoAcessoDemo.visitante;

  bool get ehComerciante => _tipoAcesso == TipoAcessoDemo.comerciante;

  bool get ehAdministrador => _tipoAcesso == TipoAcessoDemo.administrador;

  UsuarioPerfil _perfil = const UsuarioPerfil(
    nome: 'Visitante',
    email: 'Sem conta selecionada',
    telefone: '',
  );

  UsuarioPerfil get perfil => _perfil;

  // ==========================================
  // ETAPA 7 - FAVORITOS POR CONTA
  // ==========================================

  String _chaveContaFavoritos = 'visitante';

  final Map<String, Set<int>> _favoritosPorConta = {'visitante': <int>{}};

  Set<int> get _favoritosAtuais {
    return _favoritosPorConta.putIfAbsent(_chaveContaFavoritos, () => <int>{});
  }

  Set<int> get favoritos {
    return Set.unmodifiable(_favoritosAtuais);
  }

  bool isFavorite(int id) {
    return _favoritosAtuais.contains(id);
  }

  void toggleFavorite(int id) {
    final favoritosDaConta = _favoritosAtuais;

    if (!favoritosDaConta.remove(id)) {
      favoritosDaConta.add(id);
    }

    notifyListeners();
  }

  void removerFavorito(int id) {
    if (_favoritosAtuais.remove(id)) {
      notifyListeners();
    }
  }

  // ==========================================
  // AUTENTICAÇÃO REAL (API) E PERMISSÕES
  // ==========================================

  String? _token;
  DateTime? _tokenExpiraEm;
  UsuarioApi? _usuarioApi;

  // Indicates whether the user explicitly entered demo mode.
  bool _isDemoMode = false;
  // Controls automatic session expiration.
  Timer? _sessionExpirationTimer;
  bool _restaurandoSessao = false;
  String? _erroAutenticacao;
  String? _avisoSessao;

  String? get token => ehAutenticado ? _token : null;
  DateTime? get tokenExpiraEm => _tokenExpiraEm;
  UsuarioApi? get usuarioApi => _usuarioApi;
  bool get restaurandoSessao => _restaurandoSessao;
  String? get erroAutenticacao => _erroAutenticacao;
  String? get avisoSessao => _avisoSessao;

  bool get tokenExpirado {
    final expiraEm = _tokenExpiraEm;
    if (expiraEm == null) return false;
    return !_clock().toUtc().isBefore(expiraEm);
  }

  bool get ehAutenticado =>
      !_disposed &&
      !_isDemoMode &&
      _usuarioApi != null &&
      _token != null &&
      _token!.isNotEmpty &&
      !tokenExpirado;

  bool get ehModoDemo =>
      !_disposed && demoEnabled && _isDemoMode && !ehVisitante;

  // Allows access only through a valid session or explicit demo mode.
  bool get _hasValidAccess => ehAutenticado || ehModoDemo;

  bool get podeEditarPerfil => _hasValidAccess && !ehVisitante;

  bool get podeAcessarAreaComerciante => _hasValidAccess && ehComerciante;

  bool get podeAcessarAreaAdmin => _hasValidAccess && ehAdministrador;

  bool temPermissao(Set<TipoAcessoDemo> perfisPermitidos) {
    if (ehVisitante) {
      return perfisPermitidos.contains(TipoAcessoDemo.visitante);
    }

    if (!_hasValidAccess) {
      return false;
    }

    return perfisPermitidos.contains(tipoAcesso);
  }

  bool temPermissaoAutenticada(Set<TipoAcessoDemo> perfisPermitidos) {
    return ehAutenticado && perfisPermitidos.contains(_usuarioApi!.tipo);
  }

  String? consumirAvisoSessao() {
    final aviso = _avisoSessao;
    _avisoSessao = null;
    return aviso;
  }

  // Schedules automatic expiration of the current session.
  void _scheduleSessionExpiration() {
    _sessionExpirationTimer?.cancel();

    final expiration = _tokenExpiraEm;

    if (expiration == null) {
      return;
    }

    final remainingTime = expiration.difference(_clock().toUtc());

    _sessionExpirationTimer = Timer(
      remainingTime.isNegative ? Duration.zero : remainingTime,
      () {
        if (tokenExpirado) {
          unawaited(_expireCurrentSession());
        } else {
          _scheduleSessionExpiration();
        }
      },
    );
  }

  // Invalidates an expired session and clears stored credentials.
  Future<void> _expireCurrentSession() async {
    if (!tokenExpirado) return;

    await _leave('Sua sessão expirou. Faça login novamente.');
  }

  // Revalidates session expiration when the app resumes.
  Future<void> validateSessionExpiration() async {
    if (_token == null) {
      return;
    }

    if (tokenExpirado) {
      await _expireCurrentSession();
      return;
    }

    _scheduleSessionExpiration();
  }

  void _limparEstadoAuthMemoria() {
    // Cancels the expiration timer of the previous session.
    _sessionExpirationTimer?.cancel();
    _sessionExpirationTimer = null;

    _token = null;
    _tokenExpiraEm = null;
    _usuarioApi = null;
    _erroAutenticacao = null;
    _isDemoMode = false;
  }

  Future<void> _tratarNaoAutorizado(String mensagem) async {
    if (!_disposed && _token != null) await _leave(mensagem);
  }

  void _aplicarUsuarioEmMemoria({
    required String token,
    required DateTime? expiraEm,
    required UsuarioApi usuario,
  }) {
    // Disables demo mode when a real session is established.
    _isDemoMode = false;

    _token = token;
    _tokenExpiraEm = expiraEm?.toUtc();
    _usuarioApi = usuario;
    _tipoAcesso = usuario.tipo;
    _chaveContaFavoritos = 'api:${usuario.id}';
    _perfil = UsuarioPerfil(
      nome: usuario.nome,
      email: usuario.email,
      telefone: usuario.telefone,
    );
    _erroAutenticacao = null;
    _avisoSessao = null;

    // Schedules expiration for the authenticated session.
    _scheduleSessionExpiration();
  }

  // Only one authentication operation may run per session generation.
  Future<T> _exclusive<T>(Future<T> Function(int) run) async {
    if (_disposed || _operation != null) {
      throw const ApiException(message: 'Operação de sessão indisponível.');
    }
    final ticket = Object();
    _operation = ticket;
    final version = _version;
    _erroAutenticacao = null;
    try {
      return await run(version);
    } on ApiException catch (error) {
      if (!_disposed && version == _version) {
        _erroAutenticacao = error.message;
        notifyListeners();
      }
      rethrow;
    } finally {
      if (_operation == ticket) _operation = null;
    }
  }

  Future<void> _authenticate(
    Future<AuthResponse> Function() request,
  ) => _exclusive((version) async {
    final auth = await request();
    _check(version);
    if (!auth.usuario.estaAtivo ||
        auth.usuario.tipo == TipoAcessoDemo.visitante) {
      throw const ApiException(statusCode: 403, message: 'Conta sem acesso.');
    }
    final expiry = auth.expiraEm;
    if (expiry == null || !expiry.isAfter(_clock().toUtc())) {
      throw const ApiException(message: 'Sessão sem validade ou já expirada.');
    }
    try {
      await _storage(() async {
        _check(version);
        await _tokenStorage.saveSession(token: auth.token, expiraEm: expiry);
        if (_disposed) await _tokenStorage.clear();
      });
    } catch (_) {
      _check(version);
      await _leave('Falha ao salvar a sessão.');
      throw const ApiException(message: 'Falha ao salvar a sessão.');
    }
    _check(version);
    if (!expiry.isAfter(_clock().toUtc())) {
      await _leave('Sessão expirada.');
      throw const ApiException(message: 'Sessão expirada.');
    }
    _version++;
    _aplicarUsuarioEmMemoria(
      token: auth.token,
      expiraEm: expiry,
      usuario: auth.usuario,
    );
    notifyListeners();
  });

  Future<void> registrar(RegistrarRequest request) async {
    _rejectDemoEmail(request.email);
    await _authenticate(() => _authApi.registrar(request));
  }

  void _rejectDemoEmail(String email) {
    if (email.trim().toLowerCase().endsWith('@simplesfica.test')) {
      throw const ApiException(
        message: 'Use o modo demo para contas de teste.',
      );
    }
  }

  Future<void> login(String email, String senha) async {
    _rejectDemoEmail(email);
    await _authenticate(
      () => _authApi.login(LoginRequest(email: email, senha: senha)),
    );
  }

  Future<bool> restaurarSessao() async {
    if (_disposed || !ehVisitante || _operation != null) return false;
    try {
      return await _exclusive<bool>((version) async {
        _restaurandoSessao = true;
        _avisoSessao = null;
        try {
          final saved = await _storage(
            () async => (
              await _tokenStorage.readToken(),
              await _tokenStorage.readExpiration(),
            ),
          );
          _check(version);
          final value = saved.$1;
          final expiry = saved.$2;
          if (value == null || value.trim().isEmpty) return false;
          if (expiry == null || !expiry.isAfter(_clock().toUtc())) {
            await _leave('Sua sessão expirou. Faça login novamente.');
            return false;
          }
          final user = await _authApi.me(tokenOverride: value);
          _check(version);
          if (!user.estaAtivo ||
              user.tipo == TipoAcessoDemo.visitante ||
              !expiry.isAfter(_clock().toUtc())) {
            await _leave('Sessão inválida ou expirada.');
            return false;
          }
          _version++;
          _aplicarUsuarioEmMemoria(
            token: value,
            expiraEm: expiry,
            usuario: user,
          );
          return true;
        } on ApiException catch (e) {
          if (version == _version &&
              (e.isUnauthorized || e.isForbidden || e.isNotFound)) {
            await _leave(
              e.isUnauthorized
                  ? 'Sua sessão expirou. Faça login novamente.'
                  : e.message,
            );
          }
          rethrow;
        } catch (_) {
          throw const ApiException(message: 'Falha ao recuperar a sessão.');
        } finally {
          if (!_disposed &&
              _restaurandoSessao &&
              (version == _version || ehAutenticado)) {
            _restaurandoSessao = false;
            notifyListeners();
          }
        }
      });
    } on ApiException {
      return false;
    }
  }

  Future<void> atualizarUsuarioAutenticado() => _exclusive((version) async {
    if (!ehAutenticado) {
      throw const ApiException(statusCode: 401, message: 'Sessão inválida.');
    }
    try {
      final user = await _authApi.me();
      _check(version);
      if (!ehAutenticado ||
          !user.estaAtivo ||
          user.id != _usuarioApi!.id ||
          user.tipo == TipoAcessoDemo.visitante) {
        throw const ApiException(statusCode: 403, message: 'Conta sem acesso.');
      }
      if (user.tipo != tipoAcesso) _version++;
      _aplicarUsuarioEmMemoria(
        token: _token!,
        expiraEm: _tokenExpiraEm,
        usuario: user,
      );
      notifyListeners();
    } on ApiException catch (e) {
      if (version == _version &&
          (e.isUnauthorized || e.isForbidden || e.isNotFound)) {
        await _leave(e.message);
      }
      rethrow;
    }
  });

  Future<void> encerrarSessao() => _leave(null);

  void iniciarContaDemo(ContaDemo conta) {
    if (_disposed || !demoEnabled || !contasDemo.contains(conta)) {
      throw const ApiException(
        statusCode: 403,
        message: 'Modo demo indisponível.',
      );
    }
    _invalidate();
    unawaited(_clearCredentials());

    // Explicitly enables demo mode.
    _isDemoMode = true;

    _avisoSessao = null;
    _tipoAcesso = conta.tipo;

    // Não utiliza o e-mail editável do perfil.
    // A chave permanece estável durante o teste.
    _chaveContaFavoritos = 'demo:${conta.email.trim().toLowerCase()}';

    _perfil = UsuarioPerfil(
      nome: conta.nome,
      email: conta.email,
      telefone: conta.telefone,
    );

    // Prepara o exemplo comercial apenas uma vez.
    if (ehComerciante && _negocios.isEmpty) {
      _prepararExemploComerciante();
    }

    notifyListeners();
  }

  void entrarComoVisitante() => unawaited(_leave(null));

  Future<void> _leave(String? notice) {
    if (_disposed) return Future.value();
    _invalidate();
    _avisoSessao = notice;
    _tipoAcesso = TipoAcessoDemo.visitante;
    _chaveContaFavoritos = 'visitante';

    _perfil = const UsuarioPerfil(
      nome: 'Visitante',
      email: 'Sem conta selecionada',
      telefone: '',
    );

    final cleared = _clearCredentials();
    notifyListeners();
    return cleared;
  }

  void encerrarAcesso() {
    entrarComoVisitante();
  }

  void atualizarPerfil(UsuarioPerfil novoPerfil) {
    if (!podeEditarPerfil) {
      throw const ApiException(statusCode: 403, message: 'Perfil restrito.');
    }
    _perfil = novoPerfil;
    notifyListeners();
  }

  // ==========================================
  // ETAPA 7 - PREFERÊNCIAS
  // ==========================================

  bool _mostrarDicas = true;
  bool _confirmarAoSair = true;

  bool get mostrarDicas => _mostrarDicas;
  bool get confirmarAoSair => _confirmarAoSair;

  void definirMostrarDicas(bool valor) {
    if (_mostrarDicas == valor) return;

    _mostrarDicas = valor;
    notifyListeners();
  }

  void definirConfirmarAoSair(bool valor) {
    if (_confirmarAoSair == valor) return;

    _confirmarAoSair = valor;
    notifyListeners();
  }

  void restaurarPreferencias() {
    _mostrarDicas = true;
    _confirmarAoSair = true;
    notifyListeners();
  }

  // ==========================================
  // ETAPA 5 - NEGÓCIOS DO COMERCIANTE
  // ==========================================

  List<NegocioDemo> get _negocios => _catalog.businesses;
  List<VendaDemo> get _vendas => _catalog.sales;
  Set<int> get _rascunhosAnuncios => _catalog.drafts;

  void _requireMerchantAccess() {
    if (!podeAcessarAreaComerciante) {
      throw const ApiException(
        statusCode: 403,
        message: 'Área exclusiva do comerciante.',
      );
    }
  }

  List<NegocioDemo> get negocios {
    if (!podeAcessarAreaComerciante) {
      return const [];
    }

    return List.unmodifiable(_negocios);
  }

  List<VendaDemo> vendasDoNegocio(int negocioId) {
    if (!podeAcessarAreaComerciante) return const [];
    return List.unmodifiable(
      _vendas.where((venda) => venda.negocioId == negocioId),
    );
  }

  NegocioDemo? negocioPorId(int id) {
    if (!podeAcessarAreaComerciante && !negocioDisponivelPublicamente(id)) {
      return null;
    }
    for (final negocio in _negocios) {
      if (negocio.id == id) {
        return negocio;
      }
    }

    return null;
  }

  int cadastrarNegocio(NegocioDemo novo) {
    _requireMerchantAccess();
    final id = _catalog.nextBusiness++;

    final salvo = novo.copyWith(id: id);

    _negocios.add(salvo);

    administracao.sincronizarNegocioComerciante(salvo);

    notifyListeners();

    return id;
  }

  void atualizarNegocio(NegocioDemo negocio) {
    _requireMerchantAccess();
    final index = _negocios.indexWhere((item) => item.id == negocio.id);

    if (index < 0) {
      throw StateError('Negócio não encontrado.');
    }

    _negocios[index] = negocio.copyWith();

    administracao.sincronizarNegocioComerciante(_negocios[index]);

    notifyListeners();
  }

  void removerNegocio(int id) {
    _requireMerchantAccess();
    if (negocioPorId(id) == null) return;
    administracao.removerNegocioComerciante(id);
    _negocios.removeWhere((negocio) => negocio.id == id);

    _vendas.removeWhere((venda) => venda.negocioId == id);

    _rascunhosAnuncios.remove(id);

    notifyListeners();
  }

  // ==========================================
  // ETAPA 5 - PRODUTOS E SERVIÇOS
  // ==========================================

  void salvarOferta(int negocioId, Oferta oferta) {
    _requireMerchantAccess();
    final negocio = negocioPorId(negocioId);

    if (negocio == null) {
      throw StateError('Negócio não encontrado.');
    }

    final ofertas = List<Oferta>.from(negocio.ofertas);

    final index = ofertas.indexWhere((item) => item.id == oferta.id);

    if (index >= 0) {
      ofertas[index] = oferta;
    } else {
      ofertas.add(oferta.copyWith(id: _catalog.nextOffer++));
    }

    atualizarNegocio(negocio.copyWith(ofertas: ofertas));
  }

  void excluirOferta(int negocioId, int ofertaId) {
    _requireMerchantAccess();
    final negocio = negocioPorId(negocioId);

    if (negocio == null) return;

    final ofertas = negocio.ofertas
        .where((oferta) => oferta.id != ofertaId)
        .toList();

    substituirOfertas(negocioId, ofertas);
  }

  void alterarStatusOferta(int negocioId, int ofertaId) {
    _requireMerchantAccess();
    final negocio = negocioPorId(negocioId);

    if (negocio == null) return;

    final ofertas = negocio.ofertas.map((oferta) {
      if (oferta.id == ofertaId) {
        return oferta.copyWith(ativo: !oferta.ativo);
      }

      return oferta;
    }).toList();

    substituirOfertas(negocioId, ofertas);
  }

  void substituirOfertas(int negocioId, List<Oferta> ofertas) {
    _requireMerchantAccess();
    final negocio = negocioPorId(negocioId);

    if (negocio == null) {
      throw StateError('Negócio não encontrado.');
    }

    atualizarNegocio(negocio.copyWith(ofertas: ofertas));
  }

  // ==========================================
  // ETAPA 5 - VENDAS
  // ==========================================

  void registrarVenda(int negocioId, int ofertaId, int quantidade) {
    _requireMerchantAccess();
    if (quantidade <= 0) {
      throw StateError('Quantidade inválida.');
    }

    final negocio = negocioPorId(negocioId);

    if (negocio == null) {
      throw StateError('Negócio não encontrado.');
    }

    final oferta = negocio.ofertas.firstWhere(
      (item) => item.id == ofertaId,
      orElse: () => throw StateError('Oferta não encontrada.'),
    );

    if (!oferta.ativo) {
      throw StateError('Oferta desativada.');
    }

    if (oferta.preco == null || oferta.preco! <= 0) {
      throw StateError('Defina um preço válido.');
    }

    if (oferta.tipo == TipoOferta.produto) {
      final estoque = oferta.estoque ?? 0;

      if (quantidade > estoque) {
        throw StateError('Estoque insuficiente.');
      }

      final ofertas = negocio.ofertas.map((item) {
        if (item.id == ofertaId) {
          return item.copyWith(estoque: estoque - quantidade);
        }

        return item;
      }).toList();

      substituirOfertas(negocioId, ofertas);
    }

    _vendas.insert(
      0,
      VendaDemo(
        id: _catalog.nextSale++,
        negocioId: negocioId,
        ofertaId: ofertaId,
        nomeOferta: oferta.nome,
        quantidade: quantidade,
        precoUnitario: oferta.preco!,
        data: DateTime.now(),
      ),
    );

    notifyListeners();
  }

  double receitaDemo(int negocioId) {
    return vendasDoNegocio(negocioId)
        .fold<double>(0, (total, venda) => total + venda.total);
  }

  // ==========================================
  // ETAPA 5 - ANÚNCIOS EM PRÉVIA
  // ==========================================

  bool anuncioEmPrevia(int negocioId) {
    return podeAcessarAreaComerciante && _rascunhosAnuncios.contains(negocioId);
  }

  void alternarPreviaAnuncio(int negocioId) {
    _requireMerchantAccess();
    if (negocioPorId(negocioId) == null) {
      throw StateError('Negócio não encontrado.');
    }
    if (!_rascunhosAnuncios.remove(negocioId)) {
      _rascunhosAnuncios.add(negocioId);
    }

    notifyListeners();
  }

  // ==========================================
  // CENÁRIO INICIAL DO COMERCIANTE
  // ==========================================

  void _prepararExemploComerciante() {
    const negocioId = 100;

    const negocio = NegocioDemo(
      id: negocioId,
      nome: 'Tech Cell — Demonstração',
      descricao:
          'Loja fictícia de acessórios e '
          'assistência técnica de celulares.',
      categoria: 'Tecnologia',
      cidade: 'Rio Verde',
      bairro: 'Centro',
      uf: 'GO',
      endereco: 'Rua de Exemplo, 100',
      telefone: '(64) 99999-2000',
      horarios: 'Segunda a sexta: 09h às 18h',
      ofertas: [
        Oferta(
          id: 1000,
          tipo: TipoOferta.produto,
          nome: 'Cabo USB-C',
          descricao: 'Cabo para carregamento.',
          preco: 29.90,
          estoque: 12,
          destaque: true,
        ),
        Oferta(
          id: 1001,
          tipo: TipoOferta.produto,
          nome: 'Capinha protetora',
          descricao: 'Capinha para celular.',
          preco: 35,
          estoque: 8,
        ),
        Oferta(
          id: 1002,
          tipo: TipoOferta.servico,
          nome: 'Diagnóstico de celular',
          descricao: 'Avaliação inicial do aparelho.',
          preco: 40,
        ),
      ],
    );

    _negocios.add(negocio);

    _catalog.nextBusiness = 101;
    _catalog.nextOffer = 1003;

    administracao.sincronizarNegocioComerciante(negocio);

    // Simula uma venda de duas unidades.
    registrarVenda(negocioId, 1000, 2);
  }
}

class _LocalCatalog {
  _LocalCatalog(this.admin);
  final AdminDemoState admin;
  final businesses = <NegocioDemo>[];
  final sales = <VendaDemo>[];
  final drafts = <int>{};
  int nextBusiness = 100;
  int nextOffer = 1000;
  int nextSale = 1;
}
