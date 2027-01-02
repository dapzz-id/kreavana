import 'package:dart_pusher_channels/dart_pusher_channels.dart';
import '../app/app_env.dart';

class PusherConfig {
  static String get scheme => AppEnv.pusherScheme;

  static String get host => AppEnv.pusherHost;

  static int get port => AppEnv.pusherPort;

  static String get key => AppEnv.pusherKey;

  static PusherChannelsOptions get options =>
      PusherChannelsOptions.fromHost(
        scheme: scheme,
        host: host,
        port: port,
        key: key,
      );
}