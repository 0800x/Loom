# Messenger design · 6.3

The shared Flutter palette drives light, dark and OLED controls and the miniature theme previews. The launcher source and export instructions live in [the brand directory](../../assets/brand/README.md).

## Conversation

The Android Telegram sources [ChatMessageCell](https://github.com/DrKLO/Telegram/blob/master/TMessagesProj/src/main/java/org/telegram/ui/Cells/ChatMessageCell.java) and [ChatActivityEnterView](https://github.com/DrKLO/Telegram/blob/master/TMessagesProj/src/main/java/org/telegram/ui/Components/ChatActivityEnterView.java) informed the grouping and action transitions. Loom uses its own Flutter implementation.

Consecutive messages join on the sender edge when less than five minutes apart on the same local day. Search results stay independent. The sender edge is physical. Text direction is resolved separately for Persian and English. The first five messages enter at 16 ms intervals. Reduced motion skips the reveal.

## Verification

Run the messenger job in [Repository checks](../../.github/workflows/checks.yml). Tests cover quoted replies, RTL, settings, keyboard constraints and setup. Product captures use fictional conversations.
