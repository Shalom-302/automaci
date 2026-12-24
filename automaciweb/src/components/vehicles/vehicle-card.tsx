import { Fuel, Gauge, MapPin, Star } from "lucide-react";
import Link from "next/link";
import { InspectedBadge } from "@/components/vehicles/inspected-badge";
import { VehiclePhoto } from "@/components/vehicles/vehicle-photo";
import { FUEL_LABEL, formatFCFA, formatKm, TRANSMISSION_LABEL } from "@/lib/format";
import type { Vehicle } from "@/types/automaci";

export function VehicleCard({ vehicle }: { vehicle: Vehicle }) {
    const title = `${vehicle.brand} ${vehicle.model} ${vehicle.year}`;
    return (
        <Link
            href={`/vehicules/${vehicle.id}`}
            className="group flex flex-col overflow-hidden rounded-3xl bg-surface shadow-soft transition hover:shadow-lift"
        >
            <div className="relative">
                <VehiclePhoto photoKey={vehicle.photos?.[0]} alt={title} className="aspect-[4/3] w-full" />
                <div className="absolute top-3 left-3 flex flex-wrap gap-1.5">
                    {vehicle.is_inspected && <InspectedBadge compact />}
                    {vehicle.is_featured && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-night px-2.5 py-1 text-xs font-semibold text-white">
                            <Star className="size-3.5" aria-hidden /> Top Parc
                        </span>
                    )}
                </div>
                {vehicle.is_inspected && vehicle.inspection_score !== null && (
                    <span className="absolute right-3 bottom-3 rounded-full bg-surface px-2.5 py-1 text-xs font-bold text-emerald shadow-soft">
                        {vehicle.inspection_score}/100
                    </span>
                )}
            </div>
            <div className="flex flex-1 flex-col p-4">
                <h3 className="font-semibold group-hover:text-brand-dark">{title}</h3>
                <p className="mt-1 text-lg font-bold tabular-nums">{formatFCFA(vehicle.price)}</p>
                <ul className="mt-3 flex flex-wrap gap-x-3 gap-y-1 text-xs text-muted">
                    <li className="inline-flex items-center gap-1">
                        <Gauge className="size-3.5" aria-hidden /> {formatKm(vehicle.mileage_km)}
                    </li>
                    <li className="inline-flex items-center gap-1">
                        <Fuel className="size-3.5" aria-hidden /> {FUEL_LABEL[vehicle.fuel] ?? vehicle.fuel}
                    </li>
                    <li>{TRANSMISSION_LABEL[vehicle.transmission] ?? vehicle.transmission}</li>
                    <li className="inline-flex items-center gap-1">
                        <MapPin className="size-3.5" aria-hidden /> {vehicle.commune}
                    </li>
                </ul>
            </div>
        </Link>
    );
}
