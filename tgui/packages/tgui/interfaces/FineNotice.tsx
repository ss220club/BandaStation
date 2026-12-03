import { useBackend } from '../backend';
import { Window } from '../layouts';
import { PaperSheet } from './PaperSheet';
import { PrimaryView } from './PaperSheet/PrimaryView';
import type { PaperContext } from './PaperSheet/types';

export function FineNotice() {
  const { data } = useBackend<PaperContext>();
  if (data.held_item_details) {
    return <PaperSheet />;
  }
  return (
    <Window title={data.paper_name} theme="paper220" width={520} height={320}>
      <Window.Content backgroundColor={data.paper_color}>
        <PrimaryView />
      </Window.Content>
    </Window>
  );
}
