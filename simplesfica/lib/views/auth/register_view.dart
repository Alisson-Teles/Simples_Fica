
import 'package:flutter/material.dart';

import '../../models/auth_models.dart';
import '../../models/tipo_conta.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../core/main_navigation_view.dart';

class RegisterView extends StatefulWidget {
  final TipoConta tipoConta;

  const RegisterView({
    super.key,
    required this.tipoConta,
  });

  @override
  State<RegisterView> createState() =>
      _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _formKey = GlobalKey<FormState>();

  final _nomeController = TextEditingController();
  final _emailController = TextEditingController();
  final _telefoneController = TextEditingController();
  final _senhaController = TextEditingController();
  final _confirmarController = TextEditingController();

  bool _mostrarSenha = false;
  bool _mostrarConfirmacao = false;
  bool _enviando = false;
  String? _erroCadastro;

  @override
  void dispose() {
    _nomeController.dispose();
    _emailController.dispose();
    _telefoneController.dispose();
    _senhaController.dispose();
    _confirmarController.dispose();

    super.dispose();
  }

  // VALIDAÇÃO DO NOME
  String? _validarNome(String? valor) {
    final nome = valor?.trim() ?? '';

    if (nome.isEmpty) {
      return 'Informe seu nome.';
    }

    if (nome.length < 3) {
      return 'O nome deve ter pelo menos 3 caracteres.';
    }

    return null;
  }

  // VALIDAÇÃO DO E-MAIL
  String? _validarEmail(String? valor) {
    final email = valor?.trim() ?? '';

    if (email.isEmpty) {
      return 'Informe seu e-mail.';
    }

    final formatoEmail = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!formatoEmail.hasMatch(email)) {
      return 'Informe um e-mail válido.';
    }

    return null;
  }

  // VALIDAÇÃO DO TELEFONE
  String? _validarTelefone(String? valor) {
    final telefone = valor?.trim() ?? '';

    if (telefone.isEmpty) {
      return null;
    }

    final numeros = telefone.replaceAll(
      RegExp(r'\D'),
      '',
    );

    if (numeros.length != 10 &&
        numeros.length != 11) {
      return 'Informe um telefone com DDD válido.';
    }

    return null;
  }

  // VALIDAÇÃO DA SENHA
  String? _validarSenha(String? valor) {
    final senha = valor ?? '';

    if (senha.isEmpty) {
      return 'Informe uma senha.';
    }

    if (senha.length < 8) {
      return 'A senha deve ter pelo menos 8 caracteres.';
    }

    return null;
  }

  // CONFIRMAÇÃO DA SENHA
  String? _validarConfirmacao(String? valor) {
    if (valor == null || valor.isEmpty) {
      return 'Confirme sua senha.';
    }

    if (valor != _senhaController.text) {
      return 'As senhas não são iguais.';
    }

    return null;
  }

  // ENVIO DO CADASTRO PARA A API
  Future<void> _cadastrar() async {
    FocusScope.of(context).unfocus();

    if (_enviando) return;

    final formularioValido =
        _formKey.currentState?.validate() ?? false;

    if (!formularioValido) {
      return;
    }

    setState(() {
      _enviando = true;
      _erroCadastro = null;
    });

    try {
      await AppScope.of(context).registrar(
        RegistrarRequest(
          nome: _nomeController.text,
          email: _emailController.text,
          telefone: _telefoneController.text,
          senha: _senhaController.text,
          tipo: widget.tipoConta,
        ),
      );

      if (!mounted) return;

      final mensagem = widget.tipoConta == TipoConta.comerciante
          ? 'Conta criada! Você já pode acessar a área do comerciante.'
          : 'Conta criada com sucesso!';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mensagem)),
      );

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const MainNavigationView(),
        ),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _erroCadastro = e.message;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;

      const mensagem = 'Não foi possível concluir o cadastro. Tente novamente.';
      setState(() {
        _erroCadastro = mensagem;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(mensagem)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _enviando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ehComerciante =
        widget.tipoConta == TipoConta.comerciante;

    return Scaffold(
      backgroundColor: AppTheme.background,

      appBar: AppBar(
        title: const Text('Criar conta'),
      ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 500,
            ),

            child: Form(
              key: _formKey,
              autovalidateMode:
              AutovalidateMode.onUserInteraction,

              child: ListView(
                padding: const EdgeInsets.all(24),

                children: [
                  const SizedBox(height: 12),

                  Text(
                    ehComerciante
                        ? 'Cadastro de comerciante'
                        : 'Cadastro de cliente',

                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.brown,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    ehComerciante
                        ? 'Informe seus dados pessoais. '
                        'O estabelecimento será cadastrado '
                        'em uma etapa separada.'
                        : 'Preencha os campos abaixo '
                        'para criar sua conta no Simples Fica.',
                  ),

                  const SizedBox(height: 24),

                  // NOME
                  TextFormField(
                    controller: _nomeController,
                    enabled: !_enviando,
                    textCapitalization:
                    TextCapitalization.words,
                    textInputAction:
                    TextInputAction.next,

                    decoration: const InputDecoration(
                      labelText: 'Nome completo',
                      prefixIcon:
                      Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),

                    validator: _validarNome,
                  ),

                  const SizedBox(height: 18),

                  // E-MAIL
                  TextFormField(
                    controller: _emailController,
                    enabled: !_enviando,
                    keyboardType:
                    TextInputType.emailAddress,
                    textInputAction:
                    TextInputAction.next,

                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      hintText: 'usuario@exemplo.com',
                      prefixIcon:
                      Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),

                    validator: _validarEmail,
                  ),

                  const SizedBox(height: 18),

                  // TELEFONE
                  TextFormField(
                    controller: _telefoneController,
                    enabled: !_enviando,
                    keyboardType: TextInputType.phone,
                    textInputAction:
                    TextInputAction.next,

                    decoration: const InputDecoration(
                      labelText: 'Telefone (opcional)',
                      hintText: '(64) 99999-9999',
                      prefixIcon:
                      Icon(Icons.phone_outlined),
                      border: OutlineInputBorder(),
                    ),

                    validator: _validarTelefone,
                  ),

                  const SizedBox(height: 18),

                  // SENHA
                  TextFormField(
                    controller: _senhaController,
                    enabled: !_enviando,
                    obscureText: !_mostrarSenha,
                    textInputAction:
                    TextInputAction.next,

                    decoration: InputDecoration(
                      labelText: 'Senha',
                      helperText:
                      'Mínimo de 8 caracteres',
                      prefixIcon:
                      const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),

                      suffixIcon: IconButton(
                        tooltip: _mostrarSenha
                            ? 'Ocultar senha'
                            : 'Mostrar senha',

                        icon: Icon(
                          _mostrarSenha
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),

                        onPressed: () {
                          setState(() {
                            _mostrarSenha = !_mostrarSenha;
                          });
                        },
                      ),
                    ),

                    validator: _validarSenha,
                  ),

                  const SizedBox(height: 18),

                  // CONFIRMAR SENHA
                  TextFormField(
                    controller: _confirmarController,
                    enabled: !_enviando,
                    obscureText: !_mostrarConfirmacao,

                    decoration: InputDecoration(
                      labelText: 'Confirmar senha',
                      prefixIcon:
                      const Icon(Icons.lock_reset),
                      border: const OutlineInputBorder(),

                      suffixIcon: IconButton(
                        tooltip: _mostrarConfirmacao
                            ? 'Ocultar confirmação'
                            : 'Mostrar confirmação',

                        icon: Icon(
                          _mostrarConfirmacao
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),

                        onPressed: () {
                          setState(() {
                            _mostrarConfirmacao =
                            !_mostrarConfirmacao;
                          });
                        },
                      ),
                    ),

                    validator: _validarConfirmacao,
                  ),

                  const SizedBox(height: 20),

                  if (_erroCadastro != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEAEA),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.red.shade300,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Colors.red.shade700,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _erroCadastro!,
                              style: TextStyle(
                                color: Colors.red.shade900,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // BOTÃO CRIAR CONTA
                  SizedBox(
                    width: double.infinity,

                    child: ElevatedButton.icon(
                      onPressed: _enviando ? null : _cadastrar,
                      icon: _enviando
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.person_add),
                      label: Text(
                        _enviando ? 'Criando conta...' : 'Criar conta',
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  TextButton(
                    onPressed: _enviando
                        ? null
                        : () {
                            Navigator.of(context).pop();
                          },

                    child: const Text(
                      'Voltar e escolher outro tipo de conta',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
