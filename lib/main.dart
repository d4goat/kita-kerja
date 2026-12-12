import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kita_kerja/controllers/attendance_controller.dart';
import 'package:kita_kerja/controllers/auth_controller.dart';
import 'package:kita_kerja/controllers/dashboard_controller.dart';
import 'package:kita_kerja/controllers/employee_controller.dart';
import 'package:kita_kerja/controllers/master_data_controller.dart';
import 'package:kita_kerja/controllers/salary_controller.dart';
import 'package:kita_kerja/controllers/task_controller.dart';
import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/screens/dashboard_screen.dart';
import 'package:kita_kerja/screens/forgot_password_screen.dart';
import 'package:kita_kerja/screens/forgot_password_success_screen.dart';
import 'package:kita_kerja/screens/karyawan_form_screen.dart';
import 'package:kita_kerja/screens/karyawan_screen.dart';
import 'package:kita_kerja/screens/kehadiran_screen.dart';
import 'package:kita_kerja/screens/login_screen.dart';
import 'package:kita_kerja/screens/pekerjaan_form_screen.dart';
import 'package:kita_kerja/screens/pekerjaan_screen.dart';
import 'package:kita_kerja/screens/settings_screen.dart';
import 'package:kita_kerja/screens/register_screen.dart';
import 'package:kita_kerja/screens/splash_screen.dart';
import 'package:kita_kerja/screens/user_list_screen.dart';
import 'package:kita_kerja/widgets/svg_transition.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthController()),
        ChangeNotifierProvider(create: (_) => AttendanceController()),
        ChangeNotifierProvider(create: (_) => TaskController()),
        ChangeNotifierProvider(create: (_) => DashboardController()),
        ChangeNotifierProvider(create: (_) => EmployeeController()),
        ChangeNotifierProvider(create: (_) => SalaryController()),
        ChangeNotifierProvider(create: (_) => MasterDataController()),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'KerjaKita',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: Utils.neoCream,
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          textTheme: GoogleFonts.interTextTheme(
            Theme.of(context).textTheme,
          ).apply(
            bodyColor: Utils.neoBlack,
            displayColor: Utils.neoBlack,
          ),
          cardTheme: const CardThemeData(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            color: Utils.neoCream,
          ),
          dialogTheme: const DialogThemeData(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
              side: Utils.borderSideW,
            ),
            backgroundColor: Utils.neoCream,
          ),
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: Utils.neoCream,
            focusColor: Utils.neoBlack,
            border: Utils.outlinedBorder,
            focusedBorder: Utils.focusBorder,
            errorBorder: Utils.errorBorder,
            enabledBorder: Utils.outlinedBorder,
            floatingLabelStyle: TextStyle(color: Utils.neoBlack),
            prefixIconColor: Utils.neoBlack,
            suffixIconColor: Utils.neoBlack,
          ),
        ),
        initialRoute: '/',
        onGenerateRoute: (settings) {
          return PageRouteBuilder(
            settings: settings,
            transitionDuration: const Duration(milliseconds: 2400),
            reverseTransitionDuration: const Duration(milliseconds: 2200),
            pageBuilder: (context, animation, secondaryAnimation) {
              final auth = Provider.of<AuthController>(context, listen: false);
              return resolveGuardedRoute(settings, auth);
            },
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  FadeTransition(
                    opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: const Interval(0.45, 0.55, curve: Curves.easeIn),
                      ),
                    ),
                    child: child,
                  ),
                  SvgPathTransition(animation: animation),
                ],
              );
            },
          );
        },
      ),
    );
  }

  static const Set<String> _publicRoutes = {
    '/',
    '/splash',
    '/login',
    '/register',
    '/forgot-password',
    '/forgot-password-success',
  };

  /// Memastikan rute hanya dapat diakses sesuai status autentikasi & cakupan role (PRD Sec 9).
  static Widget resolveGuardedRoute(RouteSettings settings, AuthController auth) {
    final name = settings.name ?? '/';
    if (!auth.isVerified && !_publicRoutes.contains(name)) {
      return const LoginScreen();
    }

    switch (name) {
      case '/':
      case '/splash':
        return const SplashScreen();
      case '/login':
        return const LoginScreen();
      case '/register':
        return const RegisterScreen();
      case '/forgot-password':
        return const ForgotPasswordScreen();
      case '/forgot-password-success':
        return const ForgotPasswordSuccessScreen();
      case '/dashboard':
        return const DashboardScreen();
      case '/pengaturan':
      case '/settings':
        final initialTab = (settings.arguments is int) ? (settings.arguments as int) : 0;
        return SettingsScreen(initialTab: initialTab);
      case '/master-data':
        if (auth.isEmployee) return const KehadiranScreen();
        return const SettingsScreen(initialTab: 1);
      case '/profile':
        return const SettingsScreen(initialTab: 0);
      case '/karyawan':
        return const KaryawanScreen();
      case '/karyawan-form':
        if (!auth.isAdmin) {
          return auth.isEmployee ? const KehadiranScreen() : const DashboardScreen();
        }
        final args = settings.arguments as Map<String, dynamic>?;
        return KaryawanFormScreen(employeeToEdit: args);
      case '/kehadiran':
        return const KehadiranScreen();
      case '/pekerjaan':
        return const PekerjaanScreen();
      case '/pekerjaan-form':
        if (auth.isEmployee) return const KehadiranScreen();
        final args = settings.arguments as Map<String, dynamic>?;
        return PekerjaanFormScreen(taskToEdit: args);
      case '/user-list':
        if (!auth.isAdmin) {
          return auth.isEmployee ? const KehadiranScreen() : const DashboardScreen();
        }
        return const UserListScreen();
      default:
        return const LoginScreen();
    }
  }
}
