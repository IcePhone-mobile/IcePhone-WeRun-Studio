import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/mock/mock_chat_repository.dart';
import 'package:icephone_mobile/data/mock/mock_feed_repository.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';

void main() {
  group('ApiClient Static URL & Media Upload Tests', () {
    test('resolveStaticUrl correctly parses absolute and relative upload paths', () {
      final client = ApiClient.instance;

      // Null or empty
      expect(client.resolveStaticUrl(null), equals(''));
      expect(client.resolveStaticUrl('   '), equals(''));

      // Absolute HTTP/HTTPS URLs
      const httpsUrl = 'https://images.unsplash.com/photo-1?w=600';
      const httpUrl = 'http://example.com/test.png';
      expect(client.resolveStaticUrl(httpsUrl), equals(httpsUrl));
      expect(client.resolveStaticUrl(httpUrl), equals(httpUrl));

      // Relative paths
      final expectedPrefix = client.baseUrl;
      expect(client.resolveStaticUrl('/uploads/safe_123.jpg'), equals('$expectedPrefix/uploads/safe_123.jpg'));
      expect(client.resolveStaticUrl('uploads/safe_456.png'), equals('$expectedPrefix/uploads/safe_456.png'));
    });

    test('ChatViewModel and MockChatRepository uploadFile returns simulated response', () async {
      final repo = MockChatRepository();
      final vm = ChatViewModel(chatRepository: repo);

      final result = await vm.uploadFile('C:/test/sample_document.pdf', customFileName: 'sample_document.pdf');
      expect(result['url'], isNotEmpty);
      expect(result['fileName'], equals('sample_document.pdf'));
      expect(result['fileSize'], isPositive);

      await vm.sendFileMessage(
        currentUserId: 'u1',
        partnerId: 'u2',
        fileUrl: result['url'] as String,
        fileName: result['fileName'] as String,
        fileSize: result['fileSize'] as int,
      );

      expect(vm.messages.length, equals(1));
      final lastMsg = vm.messages.first;
      expect(lastMsg.msgType, equals(MessageType.file));
      expect(lastMsg.content, equals(result['url']));
      expect(lastMsg.fileName, equals('sample_document.pdf'));
    });

    test('FeedViewModel and MockFeedRepository uploadImage returns valid URL', () async {
      final repo = MockFeedRepository();
      final vm = FeedViewModel(feedRepository: repo);

      final url = await vm.uploadImage('C:/test/sample_photo.jpg');
      expect(url, isNotNull);
      expect(url!.startsWith('http'), isTrue);
    });
  });
}
