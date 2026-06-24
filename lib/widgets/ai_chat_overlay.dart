import 'package:flutter/material.dart';
import '../services/ai_service.dart';
import '../utils/colors.dart';
import '../utils/text_styles.dart';

/// Wraps any screen body with a floating AI chat button.
/// Usage: `body: AiChatOverlay(role: 'doctor', child: originalBody)`
class AiChatOverlay extends StatelessWidget {
  final Widget child;
  final String role;
  final double bottomOffset;

  const AiChatOverlay({
    super.key,
    required this.child,
    required this.role,
    this.bottomOffset = 24,
  });

  Color get _accentColor {
    switch (role) {
      case 'nurse':
        return AppColors.cardTeal;
      case 'doctor':
        return AppColors.cardBlue;
      case 'admin':
        return const Color(0xFF3949AB);
      default:
        return AppColors.primary;
    }
  }

  String get _roleLabel {
    switch (role) {
      case 'nurse':
        return 'Nurse';
      case 'doctor':
        return 'Doctor';
      case 'admin':
        return 'Admin';
      default:
        return 'Patient';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          bottom: bottomOffset,
          right: 16,
          child: _AiButton(
            role: role,
            accentColor: _accentColor,
            roleLabel: _roleLabel,
          ),
        ),
      ],
    );
  }
}

class _AiButton extends StatelessWidget {
  final String role;
  final Color accentColor;
  final String roleLabel;

  const _AiButton({
    required this.role,
    required this.accentColor,
    required this.roleLabel,
  });

  void _openChat(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => _AiChatPanel(
        role: role,
        accentColor: accentColor,
        roleLabel: roleLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'AI Assistant',
      child: Material(
        elevation: 6,
        color: accentColor,
        shape: const CircleBorder(),
        shadowColor: accentColor.withValues(alpha: 0.4),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _openChat(context),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Icon(Icons.smart_toy_outlined,
                color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Chat Panel
// ──────────────────────────────────────────────────────────────────────────────

class _AiChatPanel extends StatefulWidget {
  final String role;
  final Color accentColor;
  final String roleLabel;

  const _AiChatPanel({
    required this.role,
    required this.accentColor,
    required this.roleLabel,
  });

  @override
  State<_AiChatPanel> createState() => _AiChatPanelState();
}

class _AiChatPanelState extends State<_AiChatPanel> {
  final AiService _aiService = AiService();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<AiMessage> _history = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isLoading) return;

    _inputController.clear();
    setState(() {
      _history.add(AiMessage(role: 'user', content: trimmed));
      _isLoading = true;
    });
    _scrollToBottom();

    final reply = await _aiService.chat(
      role: widget.role,
      history: _history.sublist(0, _history.length - 1),
      userMessage: trimmed,
    );

    if (mounted) {
      setState(() {
        _history.add(AiMessage(role: 'assistant', content: reply));
        _isLoading = false;
      });
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: maxHeight + bottom,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 0),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // ── Header ────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  widget.accentColor,
                  widget.accentColor.withValues(alpha: 0.75),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.smart_toy_outlined,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('AI Assistant',
                          style: AppTextStyles.bodyMedium.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                      Text('${widget.roleLabel} Support · Powered by Groq',
                          style: AppTextStyles.caption.copyWith(
                              color: Colors.white.withValues(alpha: 0.85))),
                    ],
                  ),
                ),
                if (_history.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.delete_sweep_outlined,
                        color: Colors.white, size: 20),
                    tooltip: 'Clear chat',
                    onPressed: () => setState(() => _history.clear()),
                  ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // ── Message list ──────────────────────────────────────────
          Expanded(
            child: _history.isEmpty
                ? _buildWelcome()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    itemCount: _history.length + (_isLoading ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (i == _history.length) return _buildTyping();
                      return _buildBubble(_history[i]);
                    },
                  ),
          ),

          // ── Input ─────────────────────────────────────────────────
          Container(
            padding: EdgeInsets.fromLTRB(
                12, 8, 12, bottom > 0 ? bottom + 8 : 12),
            decoration: BoxDecoration(
              color: AppColors.white,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, -2))
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    style: const TextStyle(
                        color: AppColors.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Ask anything…',
                      hintStyle:
                          const TextStyle(color: AppColors.textHint),
                      filled: true,
                      fillColor: AppColors.grey100,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: _isLoading
                      ? AppColors.grey300
                      : widget.accentColor,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _isLoading
                        ? null
                        : () => _send(_inputController.text),
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcome() {
    final suggestions = AiService.suggestions(widget.role);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.smart_toy_outlined,
                color: widget.accentColor, size: 40),
          ),
          const SizedBox(height: 16),
          Text('How can I help you?',
              style: AppTextStyles.h6
                  .copyWith(color: AppColors.textPrimary)),
          const SizedBox(height: 6),
          Text(
            'Ask me anything or pick a suggestion below.',
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ...suggestions.map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => _send(s),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: widget.accentColor.withValues(alpha: 0.3)),
                      borderRadius: BorderRadius.circular(12),
                      color: widget.accentColor.withValues(alpha: 0.05),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.arrow_forward_ios_rounded,
                            size: 12,
                            color: widget.accentColor),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(s,
                              style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textPrimary)),
                        ),
                      ],
                    ),
                  ),
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildBubble(AiMessage msg) {
    final isUser = msg.role == 'user';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: widget.accentColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.smart_toy_outlined,
                  size: 14, color: widget.accentColor),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser ? widget.accentColor : AppColors.grey100,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
              ),
              child: Text(
                msg.content,
                style: AppTextStyles.bodySmall.copyWith(
                  color: isUser ? Colors.white : AppColors.textPrimary,
                  height: 1.45,
                ),
              ),
            ),
          ),
          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildTyping() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.smart_toy_outlined,
                size: 14, color: widget.accentColor),
          ),
          const SizedBox(width: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.grey100,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomRight: Radius.circular(16),
                bottomLeft: Radius.circular(4),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Dot(color: widget.accentColor, delay: 0),
                const SizedBox(width: 4),
                _Dot(color: widget.accentColor, delay: 200),
                const SizedBox(width: 4),
                _Dot(color: widget.accentColor, delay: 400),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  final Color color;
  final int delay;
  const _Dot({required this.color, required this.delay});

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600))
      ..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
    Future.delayed(Duration(milliseconds: widget.delay),
        () { if (mounted) _ctrl.forward(); });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 7,
        height: 7,
        decoration:
            BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}
