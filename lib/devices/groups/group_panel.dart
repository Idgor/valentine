import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../lights/color/color_panel.dart';
import '../../lights/effects.dart';
import '../../lights/lights.dart';
import '../../modes/modes.dart';
import '../../music/music.dart';

class GroupPanel extends StatefulWidget {
  const GroupPanel(this.group, {super.key});
  final LightGroup group;
  @override
  State<GroupPanel> createState() => _GroupPanelState();
}

class _GroupPanelState extends State<GroupPanel> {
  late final lights = context.read<Lights>();
  late final first = lights.members(widget.group).first;
  late Color color;
  late double brightness;
  late double temperature;
  late bool power;
  LightMode? mode;

  @override
  void initState() {
    super.initState();
    color = first.color;
    temperature = first.temperature;
    brightness = first.brightness;
    power = lights.members(widget.group).any((d) => d.power);
    mode = context.read<Modes>().byId(widget.group.effect);
  }

  void _change({Color? color, double? brightness, double? temperature}) {
    setState(() {
      this.color = color ?? this.color;
      this.brightness = brightness ?? this.brightness;
      this.temperature = temperature ?? this.temperature;
      power = true;
    });
  }

  void _save() {
    lights.adjust(
      group: widget.group,
      color: color,
      temperature: temperature,
      brightness: brightness,
      on: power,
    );
    Navigator.pop(context);
  }

  Future<void> _saveMode() async {
    final value = mode;
    if (value == null) return;
    final effects = context.read<Effects>();
    await lights.powerGroup(widget.group, true);
    if (!mounted || lights.group != widget.group) return;
    effects.select(value, toggle: false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Whole group color'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Color'),
              Tab(text: 'Modes'),
              Tab(text: 'Music'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            physics: const NeverScrollableScrollPhysics(),
            children: [
              Column(
                children: [
                  Expanded(
                    child: ColorPanel(
                      color: color,
                      brightness: brightness,
                      temperature: temperature,
                      on: power,
                      isGroup: true,
                      onPower: () => setState(() => power = !power),
                      onChange: _change,
                    ),
                  ),
                  _Save(_save),
                ],
              ),
              Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        ModePicker(
                          onSelect: (value) => setState(() => mode = value),
                          selectedId: mode?.id,
                          includeCustom: false,
                        ),
                      ],
                    ),
                  ),
                  _Save(mode == null ? null : _saveMode),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  GroupMusicPicker(
                    selectedId: widget.group.track,
                    onChanged: (id) =>
                        setState(() => lights.assign(widget.group, id)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Save extends StatelessWidget {
  const _Save(this.submit);
  final VoidCallback? submit;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(onPressed: submit, child: const Text('Save')),
    ),
  );
}
