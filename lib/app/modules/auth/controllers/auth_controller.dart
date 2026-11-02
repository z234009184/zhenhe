import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:zhenhe/app_session.dart';
import 'package:zhenhe/app/services/coin_api.dart';

import 'package:zhenhe/app/utils/qr_login_payload.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/supabase_error_util.dart';

/// 认证控制器
class AuthController extends GetxController {
  AuthController({Future<bool> Function(String code)? inviteCodeChecker})
    : _inviteCodeChecker =
          inviteCodeChecker ?? SupabaseCoinApi().checkInviteCode {
    registerInviteCodeController.addListener(_onRegisterInviteCodeChanged);
    registerInviteCodeFocus.addListener(_onRegisterInviteCodeFocusChanged);
  }

  final Future<bool> Function(String code) _inviteCodeChecker;
  int _inviteCodeValidationId = 0;
  bool _authDisposed = false;
  String _lastInviteCodeText = '';

  // 登录表单
  final loginEmailController = TextEditingController();
  final loginPasswordController = TextEditingController();
  final loginEmailFocus = FocusNode();
  final loginPasswordFocus = FocusNode();

  // 注册表单
  final registerEmailController = TextEditingController();
  final registerPasswordController = TextEditingController();
  final registerConfirmPasswordController = TextEditingController();
  final registerEmailFocus = FocusNode();
  final registerPasswordFocus = FocusNode();
  final registerConfirmPasswordFocus = FocusNode();
  final registerInviteCodeController = TextEditingController();
  final registerInviteCodeFocus = FocusNode();
  final registerInviteCodeError = Rx<String?>(null);

  // 忘记密码表单
  final forgotEmailController = TextEditingController();
  final otpController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmNewPasswordController = TextEditingController();

  // 状态管理
  final isLoginLoading = false.obs;
  final isRegisterLoading = false.obs;
  final isForgotPasswordLoading = false.obs;
  final isPasswordVisible = false.obs;
  final isConfirmPasswordVisible = false.obs;
  final rememberMe = false.obs;
  final registerPasswordText = ''.obs; // For password strength indicator
  final forgotPasswordText = ''.obs; // For forgot password strength indicator

  // 忘记密码步骤
  final forgotPasswordStep = 1.obs; // 1: 输入邮箱, 2: 输入OTP和新密码
  final otpCountdown = 0.obs;
  Timer? _countdownTimer;

  // 表单验证错误
  final loginEmailError = Rx<String?>(null);
  final loginPasswordError = Rx<String?>(null);
  final registerEmailError = Rx<String?>(null);
  final registerPasswordError = Rx<String?>(null);
  final registerConfirmPasswordError = Rx<String?>(null);
  final forgotEmailError = Rx<String?>(null);
  final otpError = Rx<String?>(null);
  final newPasswordError = Rx<String?>(null);

  // ===== 登录方式切换 =====
  /// 当前登录方式：'password' 或 'qrcode'
  final loginMode = 'password'.obs;

  // ===== 扫码登录相关 =====
  /// 扫码登录二维码内容
  final qrLoginToken = ''.obs;

  /// 扫码登录状态：idle / waiting / scanning / success / expired / error
  final qrLoginStatus = 'idle'.obs;

  /// 扫码登录错误信息
  final qrLoginErrorMessage = ''.obs;

  bool _isQrLoginStarting = false;
  int _qrLoginStartId = 0;
  HttpServer? _qrLoginServer;
  String _qrLoginServerToken = '';
  DateTime? _qrLoginExpiresAt;
  bool _qrLoginAuthorizationUsed = false;

  /// 二维码过期倒计时（秒）
  final qrCountdown = 300.obs; // 5分钟有效期
  Timer? _qrCountdownTimer;

  @override
  void onInit() {
    super.onInit();
    _loadRememberedEmail();
  }

  @override
  void onClose() {
    _authDisposed = true;
    _inviteCodeValidationId++;
    registerInviteCodeController.removeListener(_onRegisterInviteCodeChanged);
    registerInviteCodeFocus.removeListener(_onRegisterInviteCodeFocusChanged);
    registerInviteCodeController.dispose();
    registerInviteCodeFocus.dispose();
    // clean up controllers
    loginEmailController.dispose();
    loginPasswordController.dispose();
    loginEmailFocus.dispose();
    loginPasswordFocus.dispose();

    registerEmailController.dispose();
    registerPasswordController.dispose();
    registerConfirmPasswordController.dispose();
    registerEmailFocus.dispose();
    registerPasswordFocus.dispose();
    registerConfirmPasswordFocus.dispose();

    forgotEmailController.dispose();
    otpController.dispose();
    newPasswordController.dispose();
    confirmNewPasswordController.dispose();

    _countdownTimer?.cancel();

    // 清理扫码登录资源
    stopQrLogin();

    super.onClose();
  }

  /// 登录
  Future<void> login() async {
    if (!_validateLoginForm()) return;

    isLoginLoading.value = true;
    try {
      final response = await app.supabase.client.auth.signInWithPassword(
        email: loginEmailController.text.trim(),
        password: loginPasswordController.text,
      );

      if (response.session != null) {
        await _rememberQrLoginCredentials(
          userId: response.session!.user.id,
          email: response.session!.user.email ?? loginEmailController.text,
          password: loginPasswordController.text,
        );
        // 如果勾选“记住我”,保存邮箱
        if (rememberMe.value) {
          await app.storage.write(
            'remembered_email',
            loginEmailController.text.trim(),
          );
        } else {
          await app.storage.remove('remembered_email');
        }

        ToastUtil.show('登录成功');
        // 导航由 AppSession.onListenAuthState 统一处理
      }
    } on AuthException catch (error) {
      ToastUtil.show(SupabaseErrorUtil.translate(error.message));
    } catch (error) {
      ToastUtil.show('登录失败,请稍后重试');
    } finally {
      isLoginLoading.value = false;
    }
  }

  String get _normalizedRegisterInviteCode =>
      registerInviteCodeController.text.trim().toUpperCase();

  Map<String, dynamic>? get registerSignUpData {
    final code = _normalizedRegisterInviteCode;
    return code.isEmpty ? null : {'invite_code': code};
  }

  void _onRegisterInviteCodeChanged() {
    final text = registerInviteCodeController.text;
    if (text == _lastInviteCodeText) return;
    _lastInviteCodeText = text;
    // 输入变化立即作废旧请求，即使用户尚未再次失焦。
    _inviteCodeValidationId++;
    registerInviteCodeError.value = null;
  }

  void _onRegisterInviteCodeFocusChanged() {
    if (!_authDisposed && !registerInviteCodeFocus.hasFocus) {
      unawaited(validateRegisterInviteCode());
    }
  }

  Future<bool> validateRegisterInviteCode() async {
    if (_authDisposed || isClosed) return false;
    final requestId = ++_inviteCodeValidationId;
    final code = _normalizedRegisterInviteCode;
    registerInviteCodeError.value = null;
    if (code.isEmpty) return true;

    bool isCurrent() =>
        !_authDisposed && !isClosed && requestId == _inviteCodeValidationId;
    try {
      final valid = await _inviteCodeChecker(code);
      if (!isCurrent()) return false;
      registerInviteCodeError.value = valid ? null : '邀请码无效';
      return valid;
    } catch (_) {
      if (!isCurrent()) return false;
      registerInviteCodeError.value = '邀请码校验失败，请稍后重试';
      return false;
    }
  }

  /// 注册
  Future<void> register() async {
    if (_authDisposed || isClosed || isRegisterLoading.value) return;
    if (!_validateRegisterForm()) return;

    isRegisterLoading.value = true;
    try {
      final validation = validateRegisterInviteCode();
      final requestId = _inviteCodeValidationId;
      if (!await validation ||
          _authDisposed ||
          isClosed ||
          requestId != _inviteCodeValidationId) {
        return;
      }
      final response = await app.supabase.client.auth.signUp(
        email: registerEmailController.text.trim(),
        password: registerPasswordController.text,
        data: registerSignUpData,
      );

      if (response.session != null) {
        await _rememberQrLoginCredentials(
          userId: response.session!.user.id,
          email: response.session!.user.email ?? registerEmailController.text,
          password: registerPasswordController.text,
        );
        ToastUtil.show('注册成功');
        // 初始化用户资料
        await app.signUpProfile();
        // 刷新资源
        await app.refreshResources();
        // 导航由 AppSession.onListenAuthState 统一处理
      } else {
        ToastUtil.show('注册成功,请查看邮箱验证链接');
        // 切换到登录页面
        Get.back();
      }
    } on AuthException catch (error) {
      logger.e('注册 AuthException: statusCode: ${error.statusCode}');
      ToastUtil.show(SupabaseErrorUtil.translate(error.message));
    } catch (error) {
      logger.e('注册未知错误: ${error.runtimeType}');
      ToastUtil.show('注册失败,请稍后重试');
    } finally {
      if (!_authDisposed && !isClosed) isRegisterLoading.value = false;
    }
  }

  /// 发送OTP验证码
  Future<void> sendOTP() async {
    if (!_validateForgotEmailStep()) return;

    isForgotPasswordLoading.value = true;
    try {
      await app.supabase.client.auth.signInWithOtp(
        email: forgotEmailController.text.trim(),
        shouldCreateUser: false,
      );

      ToastUtil.show('验证码已发送到您的邮箱');
      forgotPasswordStep.value = 2;
      _startCountdown();
    } on AuthException catch (error) {
      ToastUtil.show(SupabaseErrorUtil.translate(error.message));
    } catch (error) {
      ToastUtil.show('发送失败,请稍后重试');
    } finally {
      isForgotPasswordLoading.value = false;
    }
  }

  /// 验证OTP并重置密码
  Future<void> verifyOTPAndResetPassword() async {
    if (!_validateOTPAndPasswordStep()) return;

    isForgotPasswordLoading.value = true;
    try {
      // 验证OTP并更新密码
      final response = await app.supabase.client.auth.verifyOTP(
        type: OtpType.email,
        email: forgotEmailController.text.trim(),
        token: otpController.text.trim(),
      );

      if (response.session != null) {
        // 更新密码
        await app.supabase.client.auth.updateUser(
          UserAttributes(password: newPasswordController.text),
        );

        await _rememberQrLoginCredentials(
          userId: response.session!.user.id,
          email: response.session!.user.email ?? forgotEmailController.text,
          password: newPasswordController.text,
        );

        ToastUtil.show('密码重置成功');
        // 导航由 AppSession.onListenAuthState 统一处理
      } else {
        ToastUtil.show('验证码无效');
      }
    } on AuthException catch (error) {
      ToastUtil.show(SupabaseErrorUtil.translate(error.message));
    } catch (error) {
      ToastUtil.show('重置失败,请稍后重试');
    } finally {
      isForgotPasswordLoading.value = false;
    }
  }

  /// 重新发送验证码
  Future<void> resendOTP() async {
    if (otpCountdown.value > 0) return;
    await sendOTP();
  }

  /// 开始倒计时
  void _startCountdown() {
    otpCountdown.value = 60;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (otpCountdown.value > 0) {
        otpCountdown.value--;
      } else {
        timer.cancel();
      }
    });
  }

  /// 返回上一步(忘记密码)
  void backToEmailStep() {
    forgotPasswordStep.value = 1;
    otpController.clear();
    newPasswordController.clear();
    confirmNewPasswordController.clear();
    otpError.value = null;
    newPasswordError.value = null;
  }

  /// 切换密码可见性
  void togglePasswordVisibility() {
    isPasswordVisible.value = !isPasswordVisible.value;
  }

  /// 切换确认密码可见性
  void toggleConfirmPasswordVisibility() {
    isConfirmPasswordVisible.value = !isConfirmPasswordVisible.value;
  }

  /// 验证登录表单
  bool _validateLoginForm() {
    bool isValid = true;
    loginEmailError.value = null;
    loginPasswordError.value = null;

    final email = loginEmailController.text.trim();
    if (email.isEmpty) {
      loginEmailError.value = '请输入邮箱';
      isValid = false;
    } else if (!GetUtils.isEmail(email)) {
      loginEmailError.value = '请输入有效的邮箱地址';
      isValid = false;
    }

    final password = loginPasswordController.text;
    if (password.isEmpty) {
      loginPasswordError.value = '请输入密码';
      isValid = false;
    }

    return isValid;
  }

  /// 验证注册表单
  bool _validateRegisterForm() {
    bool isValid = true;
    registerEmailError.value = null;
    registerPasswordError.value = null;
    registerConfirmPasswordError.value = null;

    final email = registerEmailController.text.trim();
    if (email.isEmpty) {
      registerEmailError.value = '请输入邮箱';
      isValid = false;
    } else if (!GetUtils.isEmail(email)) {
      registerEmailError.value = '请输入有效的邮箱地址';
      isValid = false;
    }

    final password = registerPasswordController.text;
    if (password.isEmpty) {
      registerPasswordError.value = '请输入密码';
      isValid = false;
    } else if (password.length < 6) {
      registerPasswordError.value = '密码至少需要6位';
      isValid = false;
    }

    final confirmPassword = registerConfirmPasswordController.text;
    if (confirmPassword.isEmpty) {
      registerConfirmPasswordError.value = '请再次输入密码';
      isValid = false;
    } else if (password != confirmPassword) {
      registerConfirmPasswordError.value = '两次输入的密码不一致';
      isValid = false;
    }

    return isValid;
  }

  /// 验证忘记密码邮箱步骤
  bool _validateForgotEmailStep() {
    forgotEmailError.value = null;

    final email = forgotEmailController.text.trim();
    if (email.isEmpty) {
      forgotEmailError.value = '请输入邮箱';
      return false;
    } else if (!GetUtils.isEmail(email)) {
      forgotEmailError.value = '请输入有效的邮箱地址';
      return false;
    }

    return true;
  }

  /// 验证OTP和密码步骤
  bool _validateOTPAndPasswordStep() {
    bool isValid = true;
    otpError.value = null;
    newPasswordError.value = null;

    final otp = otpController.text.trim();
    if (otp.isEmpty) {
      otpError.value = '请输入验证码';
      isValid = false;
    } else if (otp.length != 6) {
      otpError.value = '验证码应为6位';
      isValid = false;
    }

    final password = newPasswordController.text;
    if (password.isEmpty) {
      newPasswordError.value = '请输入新密码';
      isValid = false;
    } else if (password.length < 6) {
      newPasswordError.value = '密码至少需要6位';
      isValid = false;
    }

    final confirmPassword = confirmNewPasswordController.text;
    if (password != confirmPassword) {
      newPasswordError.value = '两次输入的密码不一致';
      isValid = false;
    }

    return isValid;
  }

  /// 加载记住的邮箱
  Future<void> _loadRememberedEmail() async {
    final email = app.storage.read<String>('remembered_email');
    if (email != null && email.isNotEmpty) {
      loginEmailController.text = email;
      rememberMe.value = true;
    }
  }

  // ===== 扫码登录方法 =====

  Future<void> _rememberQrLoginCredentials({
    required String userId,
    required String email,
    required String password,
  }) async {
    if (!GetPlatform.isMobile) return;

    try {
      await app.saveQrLoginCredentials(
        userId: userId,
        email: email,
        password: password,
      );
    } catch (error) {
      logger.w('保存扫码登录凭据失败: ${error.runtimeType}');
    }
  }

  /// 切换登录方式
  void toggleLoginMode() {
    if (loginMode.value == 'password') {
      loginMode.value = 'qrcode';
      // 切换到扫码模式时，下一帧再启动本地服务，避免桌面端点击回调阻塞界面。
      if (qrLoginToken.value.isEmpty) {
        scheduleQrLogin();
      }
    } else {
      loginMode.value = 'password';
      stopQrLogin();
    }
  }

  /// 安排启动扫码登录（生成二维码并监听）
  void scheduleQrLogin() {
    if (_isQrLoginStarting ||
        qrLoginStatus.value == 'waiting' ||
        qrLoginStatus.value == 'scanning') {
      return;
    }

    _isQrLoginStarting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed || loginMode.value != 'qrcode') {
        _isQrLoginStarting = false;
        return;
      }
      startQrLogin();
    });
  }

  /// 开始扫码登录（生成二维码并监听）
  void startQrLogin() {
    if (isClosed || loginMode.value != 'qrcode') {
      _isQrLoginStarting = false;
      return;
    }

    if (qrLoginStatus.value == 'waiting' || qrLoginStatus.value == 'scanning') {
      _isQrLoginStarting = false;
      return;
    }

    final startId = ++_qrLoginStartId;
    qrLoginStatus.value = 'waiting';
    qrLoginToken.value = '';
    qrLoginErrorMessage.value = '';
    qrCountdown.value = 300;
    _qrLoginAuthorizationUsed = false;

    unawaited(_startQrLoginServer(startId));
  }

  Future<void> _startQrLoginServer(int startId) async {
    // 先让二维码界面完成绘制，再绑定本地端口。
    await Future<void>.delayed(Duration.zero);

    if (!_isCurrentQrLogin(startId)) {
      _isQrLoginStarting = false;
      return;
    }

    try {
      final address = await _findLanIpv4Address();
      if (address == null) {
        throw const SocketException('未找到可用于扫码登录的局域网 IPv4 地址');
      }

      final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);

      if (!_isCurrentQrLogin(startId)) {
        unawaited(server.close(force: true));
        _isQrLoginStarting = false;
        return;
      }

      final token = const Uuid().v4();
      final expiresAt = DateTime.now().toUtc().add(
        const Duration(seconds: 300),
      );
      final url = 'http://$address:${server.port}/qr-login';
      final payload = QrLoginPayload(
        url: url,
        token: token,
        expiresAt: expiresAt,
      );

      _qrLoginServer = server;
      _qrLoginServerToken = token;
      _qrLoginExpiresAt = expiresAt;
      qrLoginToken.value = payload.encode();
      qrLoginStatus.value = 'waiting';
      qrCountdown.value = expiresAt
          .difference(DateTime.now().toUtc())
          .inSeconds;

      _startQrCountdown(startId);
      unawaited(_listenQrLoginRequests(server, startId));

      logger.i('扫码登录本地服务已启动: $url');
    } catch (error) {
      logger.e('启动扫码登录本地服务失败: $error');
      if (_isCurrentQrLogin(startId)) {
        qrLoginErrorMessage.value = '无法启动扫码登录服务，请确认网络和防火墙设置';
        qrLoginStatus.value = 'error';
        stopQrLogin(resetStatus: false);
      }
    } finally {
      if (startId == _qrLoginStartId) {
        _isQrLoginStarting = false;
      }
    }
  }

  bool _isCurrentQrLogin(int startId) {
    return !isClosed &&
        _qrLoginStartId == startId &&
        qrLoginStatus.value != 'idle' &&
        qrLoginStatus.value != 'expired' &&
        qrLoginStatus.value != 'success';
  }

  void _startQrCountdown(int startId) {
    _qrCountdownTimer?.cancel();
    _qrCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isCurrentQrLogin(startId)) {
        timer.cancel();
        return;
      }

      final expiresAt = _qrLoginExpiresAt;
      final remaining = expiresAt == null
          ? 0
          : expiresAt.difference(DateTime.now().toUtc()).inSeconds;

      if (remaining > 0) {
        qrCountdown.value = remaining;
      } else {
        timer.cancel();
        qrCountdown.value = 0;
        qrLoginStatus.value = 'expired';
        stopQrLogin(resetStatus: false);
      }
    });
  }

  Future<void> _listenQrLoginRequests(HttpServer server, int startId) async {
    try {
      await for (final request in server) {
        unawaited(_handleQrLoginRequest(request, startId));
      }
    } catch (error) {
      if (_qrLoginServer == server && _isCurrentQrLogin(startId)) {
        logger.e('扫码登录本地服务异常: $error');
        qrLoginErrorMessage.value = '扫码登录服务异常，请刷新二维码';
        qrLoginStatus.value = 'error';
        stopQrLogin(resetStatus: false);
      }
    }
  }

  Future<void> _handleQrLoginRequest(HttpRequest request, int startId) async {
    request.response.headers
      ..set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8')
      ..set(HttpHeaders.accessControlAllowOriginHeader, '*')
      ..set(HttpHeaders.accessControlAllowMethodsHeader, 'POST, OPTIONS')
      ..set(HttpHeaders.accessControlAllowHeadersHeader, 'Content-Type');

    if (request.method == 'OPTIONS') {
      await _writeQrLoginResponse(request, HttpStatus.noContent, {});
      return;
    }

    if (request.uri.path != '/qr-login') {
      await _writeQrLoginResponse(request, HttpStatus.notFound, {
        'ok': false,
        'message': '二维码登录地址不存在',
      });
      return;
    }

    if (request.method != 'POST') {
      await _writeQrLoginResponse(request, HttpStatus.methodNotAllowed, {
        'ok': false,
        'message': '请求方法不支持',
      });
      return;
    }

    if (!_isCurrentQrLogin(startId)) {
      await _writeQrLoginResponse(request, HttpStatus.gone, {
        'ok': false,
        'message': '二维码已失效，请刷新后重试',
      });
      return;
    }

    if (_qrLoginAuthorizationUsed) {
      await _writeQrLoginResponse(request, HttpStatus.conflict, {
        'ok': false,
        'message': '本次二维码已处理授权',
      });
      return;
    }

    final expiresAt = _qrLoginExpiresAt;
    if (expiresAt == null || DateTime.now().toUtc().isAfter(expiresAt)) {
      qrLoginStatus.value = 'expired';
      stopQrLogin(resetStatus: false);
      await _writeQrLoginResponse(request, HttpStatus.gone, {
        'ok': false,
        'message': '二维码已过期，请刷新后重试',
      });
      return;
    }

    Map<String, dynamic> payload;
    try {
      final body = await utf8.decoder.bind(request).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('请求体不是 JSON 对象');
      }
      payload = decoded;
    } catch (_) {
      await _writeQrLoginResponse(request, HttpStatus.badRequest, {
        'ok': false,
        'message': '授权信息格式无效',
      });
      return;
    }

    final token = payload['token'] as String?;
    final email = payload['email'] as String?;
    final pwd = payload['pwd'] as String?;

    if (token != _qrLoginServerToken || token == null || token.isEmpty) {
      await _writeQrLoginResponse(request, HttpStatus.forbidden, {
        'ok': false,
        'message': '二维码授权无效，请刷新后重试',
      });
      return;
    }

    if (email == null || email.isEmpty || pwd == null || pwd.isEmpty) {
      qrLoginErrorMessage.value = '登录信息无效';
      qrLoginStatus.value = 'error';
      await _writeQrLoginResponse(request, HttpStatus.badRequest, {
        'ok': false,
        'message': '登录信息无效',
      });
      return;
    }

    _qrLoginAuthorizationUsed = true;
    qrLoginStatus.value = 'scanning';
    qrLoginErrorMessage.value = '';
    isLoginLoading.value = true;

    try {
      final response = await app.supabase.client.auth.signInWithPassword(
        email: email,
        password: pwd,
      );

      if (response.session != null) {
        await _rememberQrLoginCredentials(
          userId: response.session!.user.id,
          email: response.session!.user.email ?? email,
          password: pwd,
        );
        qrLoginStatus.value = 'success';
        ToastUtil.show('扫码登录成功');
        await _writeQrLoginResponse(request, HttpStatus.ok, {
          'ok': true,
          'message': '授权成功',
        });
        stopQrLogin(resetStatus: false);
        // 导航由 AppSession.onListenAuthState 统一处理
        return;
      }
    } on AuthException catch (error) {
      _qrLoginAuthorizationUsed = false;
      qrLoginErrorMessage.value = SupabaseErrorUtil.translate(error.message);
      qrLoginStatus.value = 'error';
      await _writeQrLoginResponse(request, HttpStatus.unauthorized, {
        'ok': false,
        'message': qrLoginErrorMessage.value,
      });
    } catch (error) {
      _qrLoginAuthorizationUsed = false;
      qrLoginErrorMessage.value = '登录失败，请稍后重试';
      qrLoginStatus.value = 'error';
      await _writeQrLoginResponse(request, HttpStatus.internalServerError, {
        'ok': false,
        'message': qrLoginErrorMessage.value,
      });
    } finally {
      isLoginLoading.value = false;
    }
  }

  Future<void> _writeQrLoginResponse(
    HttpRequest request,
    int statusCode,
    Map<String, dynamic> body,
  ) async {
    request.response.statusCode = statusCode;
    if (body.isNotEmpty) {
      request.response.write(jsonEncode(body));
    }
    await request.response.close();
  }

  Future<String?> _findLanIpv4Address() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );

    final addresses = interfaces
        .expand((interface) => interface.addresses)
        .where((address) {
          final value = address.address;
          return !address.isLoopback &&
              !value.startsWith('169.254.') &&
              value != '0.0.0.0';
        })
        .map((address) => address.address)
        .toList();

    if (addresses.isEmpty) return null;
    addresses.sort(
      (a, b) => _lanAddressScore(b).compareTo(_lanAddressScore(a)),
    );
    return addresses.first;
  }

  int _lanAddressScore(String address) {
    if (address.startsWith('192.168.')) return 3;
    if (address.startsWith('10.')) return 3;
    if (_is172PrivateAddress(address)) return 3;
    return 1;
  }

  bool _is172PrivateAddress(String address) {
    final parts = address.split('.');
    if (parts.length != 4 || parts.first != '172') return false;
    final second = int.tryParse(parts[1]);
    return second != null && second >= 16 && second <= 31;
  }

  /// 刷新二维码
  void refreshQrLogin() {
    stopQrLogin();
    scheduleQrLogin();
  }

  /// 停止扫码登录
  void stopQrLogin({bool resetStatus = true}) {
    _qrLoginStartId++;
    _isQrLoginStarting = false;
    _qrCountdownTimer?.cancel();
    _qrCountdownTimer = null;
    final server = _qrLoginServer;
    _qrLoginServer = null;
    _qrLoginServerToken = '';
    _qrLoginExpiresAt = null;
    _qrLoginAuthorizationUsed = false;
    if (server != null) {
      unawaited(server.close(force: true));
    }
    if (resetStatus && qrLoginStatus.value != 'success') {
      qrLoginStatus.value = 'idle';
      qrLoginToken.value = '';
      qrLoginErrorMessage.value = '';
    }
  }
}
