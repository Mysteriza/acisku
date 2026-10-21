import React from 'react';
import {
  Activity,
  Baby,
  Banknote,
  Bike,
  Briefcase,
  Bus,
  Car,
  Circle,
  CircleDollarSign,
  Coffee,
  CreditCard,
  Dumbbell,
  Film,
  Fuel,
  Gamepad2,
  Gift,
  GraduationCap,
  HandCoins,
  Heart,
  Home,
  Landmark,
  Laptop,
  MoreHorizontal,
  Music,
  PawPrint,
  PiggyBank,
  Plane,
  PlusCircle,
  Receipt,
  Scissors,
  ShieldCheck,
  Shirt,
  ShoppingBag,
  Smartphone,
  Sparkles,
  Store,
  Tag,
  Target,
  TrendingUp,
  Utensils,
  Wallet,
  Wifi,
  Wrench,
  Zap,
  type LucideIcon
} from 'lucide-react';

export const ICON_OPTIONS: { name: string; Icon: LucideIcon }[] = [
  { name: 'utensils', Icon: Utensils },
  { name: 'coffee', Icon: Coffee },
  { name: 'shopping-bag', Icon: ShoppingBag },
  { name: 'shirt', Icon: Shirt },
  { name: 'car', Icon: Car },
  { name: 'bike', Icon: Bike },
  { name: 'bus', Icon: Bus },
  { name: 'plane', Icon: Plane },
  { name: 'fuel', Icon: Fuel },
  { name: 'home', Icon: Home },
  { name: 'receipt', Icon: Receipt },
  { name: 'zap', Icon: Zap },
  { name: 'wifi', Icon: Wifi },
  { name: 'smartphone', Icon: Smartphone },
  { name: 'credit-card', Icon: CreditCard },
  { name: 'landmark', Icon: Landmark },
  { name: 'wallet', Icon: Wallet },
  { name: 'banknote', Icon: Banknote },
  { name: 'piggy-bank', Icon: PiggyBank },
  { name: 'briefcase', Icon: Briefcase },
  { name: 'store', Icon: Store },
  { name: 'trending-up', Icon: TrendingUp },
  { name: 'gift', Icon: Gift },
  { name: 'heart', Icon: Heart },
  { name: 'activity', Icon: Activity },
  { name: 'graduation-cap', Icon: GraduationCap },
  { name: 'baby', Icon: Baby },
  { name: 'paw-print', Icon: PawPrint },
  { name: 'dumbbell', Icon: Dumbbell },
  { name: 'music', Icon: Music },
  { name: 'film', Icon: Film },
  { name: 'gamepad-2', Icon: Gamepad2 },
  { name: 'wrench', Icon: Wrench },
  { name: 'scissors', Icon: Scissors },
  { name: 'sparkles', Icon: Sparkles },
  { name: 'shield-check', Icon: ShieldCheck },
  { name: 'laptop', Icon: Laptop },
  { name: 'target', Icon: Target },
  { name: 'more-horizontal', Icon: MoreHorizontal },
  { name: 'circle-dollar-sign', Icon: CircleDollarSign },
  { name: 'hand-coins', Icon: HandCoins },
  { name: 'plus-circle', Icon: PlusCircle },
  { name: 'tag', Icon: Tag }
];

const ICON_MAP: Record<string, LucideIcon> = Object.fromEntries(
  ICON_OPTIONS.map(({ name, Icon }) => [name, Icon])
);

export const getIconComponent = (name?: string): LucideIcon =>
  (name && ICON_MAP[name]) || Circle;

interface AppIconProps {
  name?: string;
  color?: string;
  size?: number;
  withBackground?: boolean;
  className?: string;
}

export const AppIcon: React.FC<AppIconProps> = ({
  name,
  color = '#64748B',
  size = 18,
  withBackground = false,
  className = ''
}) => {
  const Icon = getIconComponent(name);

  if (!withBackground) {
    return <Icon size={size} strokeWidth={2} color={color} className={className} />;
  }

  return (
    <span
      className={`inline-flex items-center justify-center rounded-xl ${className}`}
      style={{ width: size + 18, height: size + 18, backgroundColor: `${color}1A`, color }}
    >
      <Icon size={size} strokeWidth={2} />
    </span>
  );
};
