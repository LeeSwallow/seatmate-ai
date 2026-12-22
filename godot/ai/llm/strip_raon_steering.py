"""KRAFTON Raon-1-mini 정식 GGUF에서 추론 강도 조절용 텐서 5개를 빼서
공식 llama.cpp(b12758 이후)로 읽을 수 있는 파일을 만든다. 나머지 가중치는 바이트 그대로 복사한다.

    uv run --no-project --with gguf python strip_raon_steering.py 원본.gguf 결과.gguf
"""
import sys
from pathlib import Path

from gguf import GGUFReader, GGUFValueType, GGUFWriter

SKIP_KEYS = ("general.architecture", "general.alignment", "raon1.reasoning_effort.")


def strip(src: Path, dst: Path) -> list[str]:
    if dst.exists():
        raise SystemExit(f"이미 있는 파일이라 덮어쓰지 않습니다: {dst}")
    reader = GGUFReader(src)
    arch = reader.fields["general.architecture"].contents()
    writer = GGUFWriter(dst, arch)
    if "general.alignment" in reader.fields:
        writer.add_custom_alignment(reader.fields["general.alignment"].contents())
    for field in reader.fields.values():
        if field.name.startswith("GGUF.") or field.name.startswith(SKIP_KEYS):
            continue
        kind = field.types[0]
        sub = field.types[-1] if kind == GGUFValueType.ARRAY else None
        writer.add_key_value(field.name, field.contents(), kind, sub)
    dropped = [t.name for t in reader.tensors if t.name.endswith("ffn_effort_steer.weight")]
    keep = [t for t in reader.tensors if t.name not in dropped]
    for t in keep:
        writer.add_tensor_info(t.name, t.data.shape, t.data.dtype, t.data.nbytes, t.tensor_type)
    writer.write_header_to_file()
    writer.write_kv_data_to_file()
    writer.write_ti_data_to_file()
    for t in keep:
        writer.write_tensor_data(t.data, tensor_endianess=reader.endianess)
    writer.close()
    return dropped


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    names = strip(Path(sys.argv[1]), Path(sys.argv[2]))
    print(f"뺀 텐서 {len(names)}개: {', '.join(names)}")
    if len(names) != 5:
        print("경고: 5개가 아닙니다. 파일 버전이 바뀌었는지 확인하세요.")
