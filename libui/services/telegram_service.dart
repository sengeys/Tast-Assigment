import 'telegram_delivery_service.dart';

class TelegramService {
  TelegramService._();

  static final TelegramService instance = TelegramService._();

  Future<TelegramDeliveryResult> deliverAssignment(String historyId) =>
      TelegramDeliveryService.instance.deliverAssignment(historyId);
}

typedef TelegramServiceException = TelegramDeliveryException;
