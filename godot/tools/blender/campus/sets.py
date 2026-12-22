"""그림 한 벌을 나눠 쓰는 묶음. 새 물건은 만드는 함수를 쓰고 여기 한 줄 더하면 된다."""
import props_fixtures as fixtures
import props_library as library
import props_seating as seating

SETS = {
    'seating': dict(size=2048, props=[seating.table, seating.chair]),
    'fixtures': dict(size=2048, props=fixtures.ALL, reach=0.35),
    'library': dict(size=2048, props=library.ALL, reach=0.25, dirt=0.5),
}
