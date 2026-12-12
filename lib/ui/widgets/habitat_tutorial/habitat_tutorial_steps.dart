enum HabitatTutorialDemoType {
  selectAndMove,
  deselect,
  layers,
  remove,
  dragFromTray,
}

enum HabitatTutorialSpotlightTarget { sticker, habitat, layerButton, tray }

class HabitatTutorialStep {
  const HabitatTutorialStep({
    required this.id,
    required this.title,
    required this.body,
    required this.demoType,
    required this.spotlightTarget,
    required this.tooltip,
    required this.fallbackTooltip,
  });

  final String id;
  final String title;
  final String body;
  final HabitatTutorialDemoType demoType;
  final HabitatTutorialSpotlightTarget spotlightTarget;
  final String tooltip;
  final String fallbackTooltip;
}

const List<HabitatTutorialStep> habitatTutorialSteps = [
  HabitatTutorialStep(
    id: 'select_move',
    title: 'Select & move',
    body: 'Tap an item to select it, then move and resize it.',
    demoType: HabitatTutorialDemoType.selectAndMove,
    spotlightTarget: HabitatTutorialSpotlightTarget.sticker,
    tooltip: 'Tap an item to select it, then drag to move.',
    fallbackTooltip: 'Add an item from the tray first.',
  ),
  HabitatTutorialStep(
    id: 'deselect',
    title: 'Deselect',
    body: 'Tap an empty area of the habitat to deselect.',
    demoType: HabitatTutorialDemoType.deselect,
    spotlightTarget: HabitatTutorialSpotlightTarget.habitat,
    tooltip: 'Tap empty space to deselect.',
    fallbackTooltip: 'Tap empty space to deselect.',
  ),
  HabitatTutorialStep(
    id: 'layers',
    title: 'Change layers',
    body:
        'Use the arrow button to change layers (in front or behind your dragon).',
    demoType: HabitatTutorialDemoType.layers,
    spotlightTarget: HabitatTutorialSpotlightTarget.layerButton,
    tooltip: 'Tap to move in front or behind your dragon.',
    fallbackTooltip: 'Add an item from the tray first, then select it.',
  ),
  HabitatTutorialStep(
    id: 'remove',
    title: 'Remove an item',
    body: 'Long press an item on the habitat to remove it.',
    demoType: HabitatTutorialDemoType.remove,
    spotlightTarget: HabitatTutorialSpotlightTarget.sticker,
    tooltip: 'Long press an item to remove it.',
    fallbackTooltip: 'Add an item from the tray first.',
  ),
  HabitatTutorialStep(
    id: 'drag_tray',
    title: 'Drag from the tray',
    body: 'Tap and hold an item in the tray, then drag it onto your dragon.',
    demoType: HabitatTutorialDemoType.dragFromTray,
    spotlightTarget: HabitatTutorialSpotlightTarget.tray,
    tooltip: 'Hold an item, then drag onto your dragon.',
    fallbackTooltip: 'Hold an item, then drag onto your dragon.',
  ),
];
