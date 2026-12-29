import 'package:flutter/material.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/asha/asha_dashboard_screen.dart';
import '../../screens/asha/mother_reminders_screen.dart';
import '../../screens/asha/mothers_list_screen.dart';
import '../../screens/patient/patient_dashboard_screen.dart';
import '../../screens/patient/benefits_screen.dart';
import '../../screens/patient/benefit_detail_screen.dart';
import '../../screens/maternal/register_mother_screen.dart';
import '../../screens/maternal/mother_profile_screen.dart';
import '../../screens/health_check/health_check_screen.dart';
import '../../screens/risk/risk_result_screen.dart';
import '../../screens/ai/amma_chat_screen.dart';
import '../../screens/auth/sign_up_screen.dart';
import '../../screens/auth/start_screen.dart';
import '../../services/auth_service.dart';
import '../../models/mother_model.dart';
import '../../models/risk_result.dart';
import '../../data/benefits_data.dart';


class AppRoutes {
  static const String login = '/login';
  static const String signUp = '/sign-up';
  static const String ashaDashboard = '/asha-dashboard';
  static const String patientDashboard = '/patient-dashboard';
  static const String registerMother = '/register-mother';
  static const String motherProfile = '/mother-profile';
  static const String mothersList = '/mothers-list';
  static const String healthCheck = '/health-check';
  static const String motherReminders = '/mother-reminders';
  static const String riskResult = '/risk-result';
  static const String benefits = '/benefits';
  static const String benefitDetail = '/benefit-detail';
  static const String ammaChat = '/amma-chat';
  

  /// Passed as the route argument by the debug-only preview buttons.
  static const String preview = 'preview';

  static Object? _arguments(BuildContext context) =>
      ModalRoute.of(context)!.settings.arguments;

  /// A web link can open any page. Without a login, or without the record a
  /// page needs, it leads to the start instead.
  static Widget _signedIn(BuildContext context, Widget page) =>
      AuthService().currentUser != null || _arguments(context) == preview
          ? page
          : const StartScreen();

  static Map<String, WidgetBuilder> get routes {
    return {
      login: (context) => const LoginScreen(),
      signUp: (context) => const SignUpScreen(),
      ashaDashboard: (context) =>
          _signedIn(context, const AshaDashboardScreen()),
      patientDashboard: (context) =>
          _signedIn(context, const PatientDashboardScreen()),
      registerMother: (context) => const RegisterMotherScreen(),
      mothersList: (context) {
        final opens = _arguments(context) as String?;
        return MothersListScreen(opens: opens ?? motherProfile);
      },
      benefits: (context) => const BenefitsScreen(),
      ammaChat: (context) => const AmmaChatScreen(),
      motherProfile: (context) => switch (_arguments(context)) {
        final MotherModel mother => MotherProfileScreen(mother: mother),
        preview => const MotherProfileScreen(),
        _ => const StartScreen(),
      },
      healthCheck: (context) => switch (_arguments(context)) {
        final MotherModel mother => HealthCheckScreen(mother: mother),
        _ => const StartScreen(),
      },
      motherReminders: (context) => switch (_arguments(context)) {
        final MotherModel mother => MotherRemindersScreen(mother: mother),
        _ => const StartScreen(),
      },
      riskResult: (context) => switch (_arguments(context)) {
        final RiskResult result => RiskResultScreen(result: result),
        _ => const StartScreen(),
      },
      benefitDetail: (context) => switch (_arguments(context)) {
        final BenefitScheme scheme => BenefitDetailScreen(scheme: scheme),
        _ => const BenefitsScreen(),
      },
    };
  }
}