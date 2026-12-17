/* Retevis RA685: GD32F3x0 (vermutlich GD32F330C8), 64 KB Flash, 8 KB RAM.
 * Der Werks-Bootloader belegt 0x08000000-0x08001FFF und bleibt unangetastet,
 * die App beginnt bei 0x08002000 (wie die Werks-Firmware RA685.01.005).
 */
MEMORY
{
  FLASH : ORIGIN = 0x08002000, LENGTH = 56K
  RAM   : ORIGIN = 0x20000000, LENGTH = 8K
}
