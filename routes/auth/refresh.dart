import 'package:dart_frog/dart_frog.dart';
import 'package:fit_prep_backend/controllers/auth_controller.dart';

Future<Response> onRequest(RequestContext context) =>
    context.read<AuthController>().refresh(context);
