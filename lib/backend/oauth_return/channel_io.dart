/// アプリ(Web 以外)では戻りページの知らせは無い(`rasq://oauth` のリンクで届く)。
void listenOAuthReturnChannel(void Function(String encoded) onReturn) {}
