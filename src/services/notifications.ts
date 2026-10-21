import { Capacitor } from '@capacitor/core';
import { LocalNotifications } from '@capacitor/local-notifications';
import { NotificationSchedule } from '../types';

const CHANNEL_ID = 'acisku-reminders';
const ID_BASE = 43_000;
const ID_RANGE = 10_000;

export type NotificationPermission = 'granted' | 'denied' | 'prompt' | 'unsupported';

function scheduleId(schedule: NotificationSchedule, weekday: number): number {
  let hash = 0;
  for (let index = 0; index < schedule.id.length; index += 1) {
    hash = (hash * 31 + schedule.id.charCodeAt(index)) >>> 0;
  }
  return ID_BASE + ((hash + weekday) % ID_RANGE);
}

function parseTime(time: string): { hour: number; minute: number } | null {
  const match = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(time);
  if (!match) return null;
  return { hour: Number(match[1]), minute: Number(match[2]) };
}

async function ensureChannel(): Promise<void> {
  if (!Capacitor.isNativePlatform()) return;
  await LocalNotifications.createChannel({
    id: CHANNEL_ID,
    name: 'Pengingat Acisku',
    description: 'Pengingat untuk mencatat transaksi harian',
    importance: 4,
    visibility: 1,
    lights: true,
    lightColor: '#10B981',
    vibration: true
  });
}

export async function getNotificationPermission(): Promise<NotificationPermission> {
  if (!Capacitor.isNativePlatform()) return 'unsupported';
  const result = await LocalNotifications.checkPermissions();
  return result.display as NotificationPermission;
}

export async function requestNotificationPermission(): Promise<NotificationPermission> {
  if (!Capacitor.isNativePlatform()) return 'unsupported';
  const current = await LocalNotifications.checkPermissions();
  if (current.display === 'granted') return 'granted';
  const result = await LocalNotifications.requestPermissions();
  return result.display as NotificationPermission;
}

export async function syncScheduledNotifications(
  schedules: NotificationSchedule[]
): Promise<number> {
  if (!Capacitor.isNativePlatform()) return 0;

  const permission = await getNotificationPermission();
  if (permission !== 'granted') return 0;

  await ensureChannel();

  const pending = await LocalNotifications.getPending();
  const ownIds = pending.notifications
    .map(notification => notification.id)
    .filter(id => id >= ID_BASE && id < ID_BASE + ID_RANGE);

  if (ownIds.length > 0) {
    await LocalNotifications.cancel({
      notifications: ownIds.map(id => ({ id }))
    });
  }

  const notifications: Array<{
    id: number;
    title: string;
    body: string;
    channelId: string;
    schedule: { on: { weekday: number; hour: number; minute: number }; repeats: boolean; allowWhileIdle: boolean };
    smallIcon: string;
  }> = [];

  for (const schedule of schedules) {
    if (!schedule.isEnabled) continue;
    const parsed = parseTime(schedule.time);
    if (!parsed) continue;

    for (const day of schedule.days) {
      if (day < 0 || day > 6) continue;
      notifications.push({
        id: scheduleId(schedule, day),
        title: 'Waktunya catat keuangan',
        body: schedule.message,
        channelId: CHANNEL_ID,
        schedule: {
          on: { weekday: day + 1, hour: parsed.hour, minute: parsed.minute },
          repeats: true,
          allowWhileIdle: true
        },
        smallIcon: 'ic_stat_acisku'
      });
    }
  }

  if (notifications.length === 0) return 0;

  await LocalNotifications.schedule({ notifications });
  return notifications.length;
}

export async function sendTestNotification(): Promise<void> {
  if (!Capacitor.isNativePlatform()) {
    throw new Error('Notifikasi hanya tersedia di aplikasi Android.');
  }

  const permission = await requestNotificationPermission();
  if (permission !== 'granted') {
    throw new Error('Izin notifikasi ditolak. Aktifkan izin notifikasi Acisku di pengaturan Android.');
  }

  await ensureChannel();
  await LocalNotifications.schedule({
    notifications: [
      {
        id: ID_BASE + ID_RANGE - 1,
        title: 'Tes notifikasi Acisku',
        body: 'Pengingat pencatatan berhasil dijadwalkan di perangkat ini.',
        channelId: CHANNEL_ID,
        smallIcon: 'ic_stat_acisku',
        schedule: { at: new Date(Date.now() + 5000) }
      }
    ]
  });
}
