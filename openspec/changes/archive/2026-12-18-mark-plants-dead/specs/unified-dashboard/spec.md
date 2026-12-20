# Spec Delta

## ADDED Requirements

### Requirement: Dashboard has a Dead view

The dashboard SHALL default to alive plants only. A "Dead" entry SHALL switch the grid to show only dead plants; leaving that view SHALL restore the alive-only grid. There SHALL NOT be a combined alive-and-dead view. The alive-plant count SHALL exclude dead plants.

#### Scenario: Dead plants hidden by default
- **WHEN** the dashboard loads and the collection contains dead and alive plants
- **THEN** the grid, search results, and filters show only alive plants

#### Scenario: Dead view shows only dead plants
- **WHEN** the user opens the "Dead" view
- **THEN** the grid shows only dead plants, each with a grey-filtered photo and a skull overlay

#### Scenario: Leaving Dead view restores alive grid
- **WHEN** the user leaves the "Dead" view
- **THEN** the grid again shows only alive plants

#### Scenario: All chip exits Dead view
- **WHEN** the user taps "All" while in the Dead view
- **THEN** the "All" chip is selected, the "Dead" chip is deselected, and the alive grid is shown

#### Scenario: Only dead plants shows empty alive state
- **WHEN** every plant is dead and the dashboard opens in its default view
- **THEN** the dashboard shows its empty state rather than dead plants
- **AND** the "Dead" entry remains reachable so the plants can be found

### Requirement: Dead plant detail remains reachable

A dead plant reached from the Dead view SHALL show its retained history with its dead state and dead date visible, its actions unavailable, and "Alive?!" available.

#### Scenario: Open dead plant from Dead view
- **WHEN** user taps a dead plant in the Dead view
- **THEN** the detail page shows the plant as dead, retains its history sections, and offers "Alive?!" but no edit or delete action
