import { useBackend } from 'tgui/backend';
import { Dropdown, Tooltip } from 'tgui-core/components';

import type { PreferencesMenuData } from '../types';

type JobSlotDropdownProps = {
  name: string;
};

export const JobSlotDropdown = (props: JobSlotDropdownProps) => {
  const { data, act } = useBackend<PreferencesMenuData>();
  const { name } = props;

  const currentProfileName = data.character_profiles[data.active_slot - 1];
  const assignedProfileSlot =
    data.job_preferences.find((pref) => pref.job === name)?.assigned_profile_slot ??
    null;
  const currentSlotNumber = assignedProfileSlot ?? 0;
  const currentSlotName =
    currentSlotNumber > 0
      ? data.character_profiles[currentSlotNumber - 1]
      : currentProfileName;

  const slotOptions = [
    {
      value: '0',
      displayText: currentProfileName
        ? `Активный персонаж (${currentProfileName})`
        : 'Активный персонаж',
    },
    ...data.character_profiles.flatMap((profile, index) =>
      profile
        ? [
            {
              value: String(index + 1),
              displayText: `${index + 1}. ${profile}`,
            },
          ]
        : [],
    ),
  ];
  return (
    <Tooltip
      content={currentSlotName ?? 'Активный персонаж'}
      position="top-end"
    >
      <div>
        <Dropdown
          noChevron
          iconOnly={currentSlotNumber === 0}
          icon={currentSlotNumber === 0 ? 'user' : undefined}
          width="auto"
          menuWidth="auto"
          selected={String(currentSlotNumber)}
          options={slotOptions}
          onSelected={(value: number | string) => {
            const slot = Number(value);
            act('set_job_to_profile', {
              job: name,
              profile: slot > 0 ? slot : -1,
            });
          }}
        />
      </div>
    </Tooltip>
  );
};
